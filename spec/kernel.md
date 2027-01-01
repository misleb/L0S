# The kernel

There is one event loop, `schedule` in `kernel/kernel.l0`. Each turn:

1. Wake any sleeper whose time has come.
2. Take the next ready process.
3. Arm the timer for a 10 ms slice, and `user_run` the process until it
   traps.
4. Handle the trap:
   - a system call is answered; a spawn's caller is given a fresh
     slice, since loading the child's image is the kernel's time, not
     the caller's;
   - a touch of an unmapped heap, stack or bss page gets a zeroed frame;
   - any other fault kills the process (status 139, with a line on stderr);
   - a timer interrupt preempts the process;
   - a device interrupt becomes a message to the port bound to it.

When nothing is ready, the kernel waits for an interrupt. If there is no
sleeper and no bound interrupt, nothing can ever wake anyone: it reports a
deadlock and exits with 124.

That is the loop on a board with one CPU. With more (spec §6.18; the
aarch64 virt board has as many as `-smp` gives it: four for `make demo`
and the tests, `CPUS`, and `QEMU_CPUS` for `tools/qemu-boot.sh`), the kernel stays on CPU 0. It runs
a process there itself, as on one CPU, while that process passes
messages, and hands one that computes to the others with `cpu_run`,
which hand each back when it traps, through rings in memory, with no
interrupt between CPUs. A call made on CPU 0 is a trap into the kernel
there; one made on another CPU is a trip through the rings to CPU 0 and
back, which on QEMU costs more than the call. Each pass of
`many_schedule`:

1. Take back every process that has trapped (`cpu_trapped`), and handle
   each trap as above. One a call lets go on goes where step 3 says,
   with the rest of its slice; a slice that ended on its CPU's own timer
   puts it back on the ready queue. With no process out on another CPU,
   there is nothing to take back, and nothing is looked for.
2. Wake any sleeper whose time has come.
3. Hand out or run the ready processes, each with a 10 ms slice. The
   first whose last run was 2 ms or less (`cpus_keeps`) CPU 0 runs
   itself, in a turn of at most 4 ms, its own timer set to the turn's
   end: it is passing messages, and traps soon. While no other CPU holds
   a process, one a call lets go on runs again at once, as on one CPU,
   with nothing else looked at; otherwise each trap is a pass. Every
   other ready process goes to another CPU with room, so that processes
   ready together run together; and so does one that has not run yet,
   or whose last run was longer, which may be computing, unless it is
   the only one ready and no other CPU holds a process, when nothing
   waits for CPU 0 and it runs there too (`cpus_here`). A process whose
   turn on CPU 0 a device interrupts 1 ms or more in is heavy
   (`cpus_heavy_ns`): it computes between its messages, as `sshd`
   deciphering a file does, while what the device woke waits. It goes to
   another CPU, however brief its last run and whatever else is ready,
   until 50 ms have passed since that or since its last run of 1 ms or
   more there. A turn the
   timer ends counts as the process's run, so one that computes on CPU
   0 is handed out at its next pass. Each
   other CPU holds at most two processes, one running and one to start
   the moment the first traps. A CPU handed a thread or giving one back
   within the last 500 µs, whose threads each last ran 1 ms or less, is
   chosen first, the latest of them: its thread traps soon, and the one
   queued behind it then starts at once, where an idle CPU has stopped
   polling and must be woken. Failing that, an idle CPU (`cpus_pick`).
   So processes that each wait on the next, as a file written goes from
   `install` to `fs` to `virtio-blk`, take turns on CPU 0, and those that
   compute run beside them, each on a CPU of its own. There is one ready
   queue, so a process runs on whichever CPU is chosen.
4. If nothing more can be handed out or run, wait (`cpu_wait`) for a
   CPU's trap, the timer for the soonest sleeper, or a device's
   interrupt, which all come to CPU 0.

A process out on another CPU stays in its slot, so other processes' calls
reach it: memory shared into it is mapped while it runs, `proc_info`
says it is running, and a kill marks it, to end it when it comes back,
within its slice. `kernel/cpus.l0` keeps which process each CPU holds.
When the system stops, the kernel first takes back every thread still
out, each at its trap or its slice's end (`many_halt`), so it leaves no
thread running: the board tests boot it again and again in one program.

### How the CPUs are used

The kernel counts the CPUs' use (`kernel/usage.l0`, kept in `Cpus`),
and `cpu_usage` (call 304) gives it, to `ps`, `uptime` and System
Monitor:

- **A process's CPU time**, by slot, from its start, and the CPU it last
  ran on. A thread out on CPU 1 to 3 is counted from the later of its
  hand-off and the return of the thread before it there (a CPU holds two,
  one queued behind the other) to its trap, as CPU 0 takes it back. A
  turn on CPU 0, or on one CPU a run from its pick to its park, is
  counted whole, its calls included, with one look at the clock as it
  ends, not one a trap. A thread's run in progress is counted once it
  comes back, within its slice.
- **Each CPU's busy time**: the sum of its threads' runs. CPU 0's is its
  turns running processes; the kernel also counts the time CPU 0 waits,
  in `cpu_wait` or `interrupt_wait`, so CPU 0's time neither waiting nor
  running a process is the kernel's own: its passes, the calls it
  answers for the other CPUs, and interrupts.
- **The load averages** over 1, 5 and 15 minutes, as Unix keeps them:
  every 5 s the threads ready or out on a CPU are counted (CPU 0 runs
  nothing as it counts), and each average decays toward the count as
  Linux's `calc_load` does, in fixed point of 11 bits, 2048 to 1.0. The
  kernel's wait ends for each tick, so none is missed while anything
  runs; ticks missed while nothing could run are caught up, 180 at most.

`name_list` (call 305) lists the names registered, in order, each with
its port and the pid owning it, a buffer's worth from the i-th, for
`ps`'s SERVES, `names`, and System Monitor's Provides.

**Nothing a process does can crash the kernel.** Every buffer, count,
address, path and interrupt number is checked against the kernel's own
records before it reaches a builtin that could raise a runtime error.
`kernel_virt_test.l0` fuzzes this with threads that make hundreds of calls
with random registers.

| File | What it holds |
|---|---|
| `common/abi.l0` | call numbers, error codes, limits, the address-space layout, little-endian helpers, argument encoding |
| `common/initramfs.l0` | the newc archive: parsing it, paths, entry kinds, and a writer for tests |
| `common/queue.l0` | a FIFO queue of any type, shared with user programs |
| `common/klog.l0` | the log's records, their levels, bytes and the lines `dmesg` prints, shared with user programs |
| `kernel/log.l0` | the ring of the kernel's log: stamping, dropping the oldest, and reading from a number |
| `kernel/inittab.l0` | `/etc/inittab`: parsing it, and checking it against the archive |
| `kernel/memory.l0` | what each address is for, by where a process's image lies; which pages to map before a copy, and which it may write; which heap pages a release names; where device regions and DMA pages go, from a pool of a process's device pages that takes back pages given up in any order; the code and rodata processes share, by their bytes' hash; which frames to free when a process ends |
| `kernel/elf.l0` | a program's ELF: its headers read and checked against L0's process spec (`l0 spec process`), its segments, entry, and heap |
| `kernel/mounts.l0` | the mount table: the initramfs or the system volume at `/` and the volumes at `/Volumes/LABEL`, where a path's file is and the path its server is asked for, and where a rename goes |
| `kernel/ipc.l0` | ports, their message queues, each message numbered as it is queued, names, registered, let go and listed, each process's set of ports to wait on and which of them holds the oldest message, and the mount table, whose volumes go with their ports |
| `kernel/sched.l0` | sleepers and the timer's deadline |
| `kernel/cpus.l0` | the other CPUs: which process each holds, with its slice's deadline, which CPU a process goes to next, a kill waiting for one to come back, and what `cpu_trapped` gives; and `usage.l0`'s counts beside them |
| `kernel/usage.l0` | how the CPUs are used: each process's CPU time, last CPU and start, each CPU's busy time, CPU 0's waiting, the load averages, and the records `cpu_usage` gives |
| `kernel/pids.l0` | which slot of the process table, and which pid, a new process gets |
| `kernel/syscall.l0` | a trapped context decoded into a `Call` |
| `kernel/process.l0` | creating a process from its ELF's segments, sharing its code and rodata with processes whose are the same, demand-paging, heap pages released, copying in and out of, mapping devices and DMA pages into, and the open files of a process |
| `kernel/kernel.l0` | the state, every call's handler, traps, the loop, and boot |

All of these except `process.l0` and `kernel.l0` are pure and tested on the
host. The kernel itself is tested on the board.

## Ports, sets and names

A process waits on one port (`port_receive`) or on its *set*, up to 32
ports of its own that `port_set` names (calls 300 to 302, in
[System calls](syscalls.md)). The kernel keeps each process's set in
`Ipc`, by pid, and numbers every message as it is queued on any port,
so a receive on the set takes the lowest numbered of the messages first
in their ports' queues, the oldest across them, and a busy port starves
none. A process waiting on its set is `ReceivingSet`, which `proc_info`
gives as `state_receiving_set`, 10, its detail how many ports the set
holds, and `ps` as "waiting for a message on N ports". A send to any
port of the set wakes it, given the oldest message, which may be
another port's; a send to a port outside it does not. A port closed
leaves its owner's set, and a set goes with its process. The kernel
writes the message as a receive on one port does, the sender's pid and
the payload, and then the port, a u32.

A name stays registered until its owner exits, or lets it go with
`name_unregister` (call 303), which only a process owning the name's
port may do; it is free for `name_register` at once.

## The kernel's log

Every message the kernel and the drivers report is kept in a ring in the
kernel, as Linux keeps its own for `dmesg`, so that what booted can be
read again after the serial line has scrolled, or on a board with no
serial console, from the desktop's Terminal or the MCP's `dmesg` tool. A
message is a record: a number, from 0 in the order logged; the time in
nanoseconds since boot; the pid that logged it, 0 for the kernel; a level
(0 error, 1 warning, 2 info, 3 debug); and a line of at most 512 bytes of
text, which says who as `NAME: WHAT`. The ring holds 64 KiB of records
(`log_bytes`); a new one drops the oldest while it is over, so the first
number `dmesg` reads says how many were dropped.

Logging is call 294 (`log_write`) and reading call 295 (`log_read`); the
kernel's own messages go in by the same path, as `l0s: ...` with pid 0.
Every message but a debug one is also written to the kernel's standard
error as it is logged, which is the serial line, so the serial console
shows each as it happens, from the first line the kernel says: nothing is
held back for `uart`, and nothing is replayed when it starts. `dmesg` is
how to read the rest, and what was said before a program started.

The kernel says, as it boots (`banner_lines`): its CPU and boot
arguments; the pages of memory free; how many CPUs, as `l0s: 4 CPUs: the
kernel and brief processes on CPU 0, the rest on CPUs 1 to 3`; how a process's memory is
laid out, images and heaps, stacks, device and DMA pages; its limits; the
initramfs's size and entries. L0 has no builtin for the board's RAM,
timer or interrupt controller, so it says nothing of them. It logs
at the debug level each process it starts, and at info each volume
mounted or unmounted and `/` becoming a volume. Each driver says what it
found as it starts to serve, as `sdhci` does (see the `l0s-dev` skill's
"What a driver says").

## Processes and pids

The process table has 255 slots, so at most 255 processes are alive at
once, but any number may run over the kernel's life. A pid names a slot
in its low 8 bits, and in the bits above, how many times that slot was
given before: the first 255 pids are 1 to 255, and slot 2's second
process is pid 258. So a slot is reused but a pid never is, and a pid
kept after its process has gone, by a waiter, a typed `kill`, or a
queue, names nothing rather than whoever has its slot now: calls on it
give -1, as for a pid never used.

A process that exits keeps its slot, so that `proc_wait`, `proc_watch`
and `proc_info` can still report its status, until a new process needs
the slot. The kernel ([kernel/pids.l0](../kernel/pids.l0)) gives a new
process, searching on from the slot it last gave:
1. a slot never used;
2. otherwise one whose process exited, and whose status was given to
   someone, by a wait or an exit notice, or whose parent has gone, so no
   one will ask;
3. otherwise the oldest other exited one, whose status is then lost.

It gives none, and spawning fails with -5, only when all 255 are alive.

## A process's memory

The layout is fixed by L0's process spec, `l0 spec process`. A program's image is an ELF, as
`l0 build --target proc` writes them, and
[kernel/elf.l0](../kernel/elf.l0) reads and checks its headers.

| Address | What | Mapped |
|---|---|---|
| `0xC0000000` | the image's segments, code, rodata, and data, ending below `0xD0000000` | at load, the pages holding the file's bytes, each with its segment's flags: code readable and executable, rodata readable, data readable and writable; code and rodata the same frames as another live process's, where its are the same bytes (see Sharing below) |
| the rest of a segment | its bss, zero | on first touch, with the segment's flags |
| from the page after the image to `0xD8000000` | heap | on first touch, RW; unmapped again, its frame freed, when the runtime releases it (call 12) in a run of 16 MB or more, or with 128 MB or less of frames left |
| to `0xE8000000` | stack, `sp` starting at the top | on first touch, RW |
| `0xE8000000` to `0x100000000` | nothing: a touch faults, and a buffer there is refused | never |
| `0x2000000000` to `0x4000000000` | the high user range (`l0 spec process`), 128 GB: device regions, DMA pages, and shared pages | by the `region` and `dma_alloc` calls, for programs with a `dev` line only; by `shm_alloc` and `shm_share`, for any. A copy in or out of a process lies wholly in this range or wholly in the low one |

A process starts at its image's `e_entry`. The kernel starts only an ELF
of the process spec's for this CPU: static, `ET_EXEC`, at most three
page-aligned `PT_LOAD`s in order, none writable and executable, within
its file and the image's range; anything else, the raw images earlier
toolchains wrote among it, is "not a program", -6. A store to its code
or rodata faults, and the process is killed, as does a touch of a page
between its segments.

The kernel copies in and out of a process only through pages it mapped
itself. A buffer on a device's registers, or outside the user range, gets
-5, and so does one the kernel would write into the process's code or
rodata, which it may not write itself. DMA pages are ordinary memory the
kernel mapped, so a buffer there is accepted.

**DMA.** A device such as the virtio-gpu reads and writes memory itself,
at addresses it is given in its registers. `dma_alloc n` maps n fresh
frames at the caller's next device pages and returns the first one's
address. A process's device pages, the high user range from
`0x2000000000`, are
given out as a pool: its next ones are the first run of pages it gave
up that holds them, highest first, or else the pages above all it was
ever given. `dma_address va` gives where the device reaches the page
holding va, from L0's `frame_address`, and `dma_addresses va n` the same
of n pages from it in one call, as the display driver takes a buffer's
thousands of pages. The pages are consecutive in the process,
but not necessarily for the device, so a driver gives the device one
address per page, or merges the runs that happen to be consecutive.
A `region` call over DMA pages (`dma_open` in `l0s.l0`) returns the same
address, so the driver reads and writes them with `region_get32` and the
rest. The proc runtime keeps at most 64 regions open at once, which is
why the pages are mapped together rather than as one region each; one
closed (`close_region`, or `shm_region_free` for shared pages) frees its
place for another.

**Shared memory.** `shm_alloc n` is `dma_alloc` for any process: n zeroed
pages at its next device pages, with no `dev` line needed. Both take
their frames from the kernel's pool of zeroed frames first, which it
makes while it has nothing else to run (`memory.l0`'s pool), so a
large buffer is mapped without waiting for L0's `frame_new` to zero
each page; a file window's pages come from it too.
`shm_share va n pid` maps n of the caller's shared or DMA pages from va
into pid's next device pages as well. They are the same frames, so a
write by either is seen by both. It returns where pid sees them, for the
caller to tell pid. `shm_share_read va n pid` maps them into pid read
only: a write of pid's there faults, which ends pid, and leaves the
pages and their owner as they were; the font service shares its strikes
so. A `region` over one's own shared pages works without
a `dev` line too, so any process reads and writes them with `dma_open`.
`dma_address` stays for drivers alone: only they learn where a device
reaches memory.

**Taking it back.** Both are L0's `space_unmap` (spec §6.13).
`shm_unmap va n` gives up n of the caller's own shared or DMA pages from
va: they are unmapped, and each frame is freed once no process maps it.
Their addresses return to its pool of device pages, joined to any free
pages beside them, in whatever order they are given up, so a process
that shares and gives up in turn reuses its pages rather than running
out; pages taken back by `shm_revoke`, and those a call reserved but
could not map, return too. A driver may give up its own too: its doing so says its device is
done with them. `shm_revoke va n pid` takes back from pid every mapping
it has of the caller's n pages from va, so a process can withdraw what
it shared; never from a driver, whose device may have been given their
addresses, as a driver cannot be killed either. Either way, a process
that touches a page it no longer has is ended, as for any device page
with nothing mapped.

When a window closes, the display driver and `wm` both give up its two
buffers, the content's and the chrome's: the driver once the screen
no longer shows them, on `forget`, and `wm` after that. So a closed
window's memory is freed once its `vt` has ended too.

**File windows.** The first time a process opens a file on a volume
whose server is another live process, the kernel maps 16 fresh pages,
64 KB, into that server's device pages, the process's window to it
([kernel/memory.l0](../kernel/memory.l0)'s `Window`). It tells the
server first, by a `window_notice` from pid 0 on the server's port
(`wndw`, then the client's pid, the pages' address and their count,
u32s), which no process can send, so the server never takes a page it
was not given for one. The notice is queued before the open's request,
on the same port. A queue with no room for it has the window taken back
at once, and the open waits for room as any request does. Later opens
reuse the window, one a client per server. A server with no device
pages left, or a kernel out of frames or near its heap's reserve, has
the open refused -5. The server gives the window back with `shm_unmap`
once its client exits, which it watches: `fs` does. The kernel forgets
the window then, and when the server ends, its pages freed with its
other shared pages, so it never writes into a pid given again. It also
forgets a window once the server unmaps any page of it, or has one
taken back, so one it keeps is always mapped whole.

A file `write` of the process to that server copies up to 64 KB of its
buffer into the window (`space_write`) and sends `writew H N`, with no
bytes in the message; a `read` sends `readw H N`, and once the server
answers how many bytes it put at the window's start, copies those into
the process's buffer (`space_read`). A call of more is answered with
what one request moved, as before, and the runtime asks again. With no
window, as for a server that is the caller itself or gave its window
up, both go in messages as they did, 4 KB a request.

**Releasing.** While a process runs, its runtime names the whole heap
pages that its allocator has freed by call 12, `release` (`l0 spec process`).
The kernel unmaps each one it has mapped and frees its frame, and a later
touch of the page gets a zeroed frame again, as a first touch does. So a
process holds the heap it uses now, not the most it ever used. Its servers
run from boot to shutdown, so without this the frames they touched once
would never come back.

It does so for a run of 16 MB or more (`release_run_min`), or once the
board has 128 MB of frames or less left (`release_floor`); a shorter run
stays mapped. A runtime that frees a block mostly fills those pages again
soon, and each unmapped page costs a fault when it is touched again and a
TLB flush on every CPU when it is unmapped: `install`'s copy onto a RAM
volume, unmapping every release, took 2 million faults, 50 s on one CPU
and twice that on several, and keeping the short runs, 25 s on any. A
page kept is named again when it next comes free, and none can be taken
back later, as the runtime may have filled it since: so a process keeps
the small blocks it freed while memory is plenty, and gives them back
only as it frees them again once memory is low.

**Sharing.** Processes running the same program share its code and
rodata. Once a new process's image is loaded, each of its read-only
segments is compared with those the kernel already shares at the same
address, of the same length and flags, whose bytes hash alike: read out
of the new space and out of one that maps the other, the two compared
whole, so a hash alone never decides. If they are the same, the new
process maps the shared frames, and its fresh ones are freed; if none is,
its segment is shared from then on. It is the bytes that decide, not the
path, so a program started from the initramfs and the same one from a
volume share too. A segment over 8 MB is not shared, as comparing reads
it into the kernel's heap twice, and the data segment, which a process
writes, never is. So the shells and terminals of the desktop hold one
copy of `sh`'s and `vt`'s code between them.

**Freeing.** When a process ends, the kernel gives back its space with
`space_free`, which takes its page tables and every mapping with it, and
then, with `frame_free`, every frame of it that no other space maps
(spec §6.13; `kernel/memory.l0`'s `Mem` decides which):
- Its heap and stack frames, and its image's data, are its alone, so they
  are freed at once.
- A shared or DMA frame may be mapped by other processes too, and so may
  a frame of its image's code or rodata, so the kernel counts each such
  frame's mappings, and frees it once the last process mapping it has
  ended. Freeing one still mapped would be a runtime error, `frame still
  mapped`.
- A driver's DMA and shared frames are never freed: its device may still
  hold their addresses, as the device keeps going after its driver ends.

A frame the host gives again is zeroed, so a process sees only zeroed
memory, whatever ran before it. If the host runs out while a process is
being made, what was made for it is freed again.

The kernel's own heap holds a record of every page it gives, so it also
refuses a page once its heap is down to a reserve of 64 MB
(`heap_reserve` in `kernel/process.l0`, read with L0's `heap_left`), as
if no frame were left: a fault ends the process, a `shm_alloc` or
`dma_alloc` is refused, a spawn fails. The reserve finishes the call and
ends the process. It is large because `heap_left` counts free bytes, and
on a heap full of page records they lie in pieces that a new value of
another size cannot use: on a 96 MB heap the kernel stopped with `heap
exhausted` and 38 MB free behind a reserve of 32 MB.

## Limits

- **The kernel has a heap of 192 MB and a stack of 16 MB**, the Makefile's
  `KERNEL_HEAP_MB` and `KERNEL_STACK_MB`, which `l0 build` and `l0 test`
  give the board's layout; the RAM past them, below the user range, is
  the frame pool, about 1,840 MB at `-m 2G`. The heap keeps a record of
  every page given, about 128 MB with the whole pool given, and the
  kernel's copy of the initramfs; the demo's kernel peaked at 20.5 MB,
  12.3 MB of it that copy, and under 8 KB of stack. **An initramfs is at
  most 48 MB**, the heap less 144 MB, since the kernel keeps all of it:
  `mkinitramfs` refuses a larger one, and naming a larger
  `KERNEL_HEAP_MB` raises both. With the heap's 64 MB reserve kept back
  (see above), the 192 MB heap records fewer pages than the whole pool,
  so the last of the pool is refused for want of heap, never given; a
  smaller heap refuses more, and the kernel goes on. Ports and the messages queued on them,
  and the pages one shared region maps into many processes, are not yet
  bounded but by the heap, so a process that makes enough full ports, or
  shares one region with enough processes, can exhaust it.
- **The kernel's log keeps 64 KiB of records**, about 1,500 lines of the
  usual length, and a message is at most 512 bytes (see
  [The kernel's log](#the-kernels-log)); older messages are dropped as
  newer ones come, and `dmesg` says how many.
- **At most 255 processes alive at once**, the table's slots (see
  [Processes and pids](#processes-and-pids)), and a status no one asked
  for is lost once 255 newer processes have needed its slot.
- A process's image and stack pages stay mapped until it ends, and so do
  the heap pages its allocator keeps: the 4 chunks it holds back and the
  blocks on its free lists, which it cuts from next. Only the whole heap
  pages it frees are released, by call 12 (see
  [Releasing](#a-processs-memory)), and only shared and DMA pages are
  given up or taken back otherwise.
- **A process has 128 GB of device pages**, its shared, DMA and device
  memory mapped at once, in the high user range, whose page tables L0
  makes a gigabyte at a time as pages there are first mapped and gives
  back with the space. Pages it gives up are given again, but a
  request's pages must lie together, so pages in holes too small for it
  are passed over for fresh ones above them. `virtio-gpu` and `hvs` map
  every window's buffers, four times as many pages at scale 2, about
  140 MB for a big window at 4K, which the 384 MB above the stack, where
  device pages were before L0 gave the high range, could not hold for
  more than two or three; `wm` keeps only the first page of each client
  buffer once the display has it, which names the buffer, and gives up
  the rest. The kernel's file-window notice carries its address as a
  u64 (`abi.l0`'s `window_notice`).
- **A region's base in the high range is a process's own DMA pages
  only if it maps that page**; any other base there is a device's, so a
  board's registers may lie in it.
- **The pool of zeroed frames holds at most 64 MB** (16,384 frames,
  `memory.l0`'s `pool_cap`), made while CPU 0 has nothing to run, 128 at
  a time, only while 128 MB of frames are left and the heap has 32 MB
  past its reserve, and given back as fewer than 64 MB are left. A
  call that maps more pages than the pool holds makes the rest as it
  needs them, at 2.75 µs a page on a Pi 5, all on CPU 0.
- Round-robin scheduling with 10 ms slices, from one ready queue. A
  process woken by a message runs once a CPU has room, which with every
  CPU busy is the end of a slice, not at once.
- **The kernel runs on CPU 0 alone**, as
  [probes/smp](../probes/smp/REQUEST-multiple-cpus.md) asked of L0: every
  system call, and so every message, is handled there, one after another,
  however many CPUs run processes. A process is one thread, so it uses
  one CPU at most. A kill of a process out on another CPU takes effect
  when it comes back, within its slice. L0's `cpu_wait` gives back a
  CPU's trap before a device's interrupt, so a kernel kept busy by traps
  takes interrupts late. Several CPUs have run on QEMU's aarch64 board
  and the Pi 5.
  L0 starts no other CPU on the riscv64 board.
- **On QEMU, more CPUs gain only where processes compute.** A call made
  on another CPU is a trip through the rings to CPU 0 and back, which
  costs more than the call, so processes passing messages run on CPU 0,
  one at a time, as on one CPU, and four CPUs are no faster at it than
  one, and a little slower. Timed with
  [tools/cputimes](../tools/cputimes) (roadmap 0002's log has the
  method), on one CPU and on four: the e2e case `install` 2.76 s and
  2.80 s, `install_boot` 3.26 s and 3.35 s, which overlap from run to
  run; 9,000 pings between two processes 2.41 s and 2.65 s, about 2 µs a
  round trip more, from the kernel's own steps between CPU 0's runs,
  and less on a quiet host; three processes that compute beside one
  passing messages 18.7 s and 0.53 s; the demo's desktop on the screen
  1.3 s and 1.0 to 1.1 s. Before CPU 0 ran processes itself, four took
  3.55 s, 4.40 s, 3.35 s and 2.9 to 23 s of those. The demo and the
  tests boot with four (`CPUS`, `QEMU_CPUS`; `CPUS=1` for one). Every
  step of CPU 0's own between a process's runs costs on QEMU, a read of
  the kernel's record a quarter of a µs, so the path between them does
  as few as it can (step 3 of the loop, at the top). With the disk in
  `build/`, as `make e2e` has it, the host's own disk syncing it varies
  these by half or more, and a busy host slows four CPUs more than one.
  `make test-virt` runs every board test on one CPU and on four.
- Images are copied from the archive, or a volume's file, into fresh
  frames for every process that runs them, before its code and rodata
  are found to be another's and those frames freed again, so starting a
  program costs a copy and a compare whether or not it shares. Its data
  is never shared, nor a segment over 8 MB. Besides these, only pages
  made with `shm_alloc` or `dma_alloc` can be shared, and a share cannot
  be taken back from a driver.
- Interrupts the kernel enables stay enabled (L0 cannot disable one). If a
  driver exits while its device keeps the interrupt raised, the kernel ends
  each one as it comes.
- Only ELF images run: a raw one, as toolchains before L0's roadmap item
  0093 wrote them, is refused, so programs built by one must be built
  again.
- Nothing cleans the data cache or invalidates the instruction cache
  after an image is loaded: neither the kernel nor L0 has a way to.
  QEMU keeps the two coherent, so this is fine there, but a board that
  does not would run stale instructions.
- **A process has one set of ports**, of at most 32: a library that
  waits on ports of its own beside a program's must share the program's
  set, and a set changed is given whole again. A receive on a set
  copies the message once in the process, to drop the port after it
  (`set_message_of`), since `supervisor_receive` gives back one range of
  bytes and no word beside it.
- A failed receive reports no reason. `supervisor_receive` gives no bytes
  when the kernel's word is negative (spec §6.15), so `RecvFailed` stands
  for every failure, and for no message yet.
- An exit status is 32 bits, to `wait_pid` as in an exit notice: a
  status outside a signed 32-bit number is read back as its low 32 bits.
