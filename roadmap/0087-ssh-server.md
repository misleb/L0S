# 0087: An SSH server: a shell on the board from another machine

Track: Network · Status: active · Needs: 0071's libraries (met) · Spec: network.md, programs.md, pi5.md, testing.md

## Why

A board's shell is on its serial line, or in a Terminal window on the
desktop. A Pi 5 playing a slideshow has no desktop: `hvs-show` holds the
screen and `showoff` the keyboard, so the serial line is the only way in.
Changing what it starts (`startup`, [boot.md](../spec/boot.md#changing-what-starts)),
reading `dmesg` or playing another show then needs a UART cable. With
the network up in the slideshow preset, an SSH server gives the same
shell from any machine on the network, with the `ssh` already on it.

[0071](0071-ssh-client.md) has the pieces: Ed25519 signs as well as it
checks, X25519, the ciphers, the packets, keys, and the wire format. What
it lacks is the server's side of each exchange, and a terminal served
over a channel.

## Done when

- `/sbin/sshd` listens on TCP port 22 and lets in, by public key, the
  keys in `/etc/ssh/authorized_keys`: OpenSSH's `ssh` gets a shell, `sh`
  on a terminal sshd serves, and runs a command, its output and exit
  status coming back.
- Its host key is `/etc/ssh/ssh_host_ed25519_key`, made at random by
  sshd at its first start where `/` can be written, or staged by `make
  ssh-etc`. It is never in a release.
- The transport, the authentication and the channel are host-tested
  libraries. The transport is tested against `proto/ssh.l0`'s client and
  against vectors written apart from both. An e2e case has the host's
  OpenSSH `ssh` log in to QEMU.
- On a Pi 5 playing a slideshow, `ssh` from a laptop gets a shell, and
  `startup revert` there brings the desktop back at the next boot.

## Steps

- [x] **The transport**, `proto/sshd.l0`: the server's side of
      `proto/ssh.l0`'s exchange. The version lines, the KEXINITs,
      curve25519-sha256 with the strict exchange (kex-strict-s), the
      exchange hash signed by an Ed25519 host key, NEWKEYS with each
      direction keyed from the other end's letters, and `ssh-userauth`
      accepted. Packets after that are handed to the caller. Tested by
      running `proto/ssh.l0`'s client against it on the host, with each
      cipher.
- [x] **Authentication**, `proto/sshdauth.l0`: `publickey` against
      `authorized_keys`. A query without a signature is answered PK_OK,
      and a signature is checked over the session id and request,
      Ed25519 and ECDSA P-256 and RSA alike (sshkey.l0). `none` and
      `password` are refused, as L0S has no users or passwords. Tested by
      the client's own login.
- [x] **The session channel**, `proto/sshdchan.l0`: `session` opened,
      `pty-req` taken and kept, `window-change` ignored, `shell`,
      `exec`, `env` refused, the windows kept, EOF, and `exit-status`
      and close once the process ends.
- [x] **`/sbin/sshd`**: listens with `tcp_listen 22`. Each connection
      serves a terminal (tty.l0's requests, the line editor uart uses)
      and runs `/bin/sh` on it, or `sh -c` for a command, watching its
      exit. Several connections at once, each with its own state. The
      host key is read, or made with `random` and written once.
- [x] **The e2e case** `sshd`: QEMU with a host port forwarded to 22.
      The host's `ssh` runs a command, `exit 3` for its status, then a
      shell on a pty that types a line and exits, by a key in the case's
      `authorized_keys`, and is refused with another key.
- [x] **The presets**: `sshd` started by the Pi 5's `desktop` and
      `slideshow`, with the catalog (startup_services.l0) knowing it and
      that it comes after `inet`.
- [ ] **The Pi 5**: a slideshow card reached from a laptop, and the
      login timed.

## Spec changes

- network.md: the SSH server, what it takes and refuses, and its Limits
  (one host key type, no password, no port forwarding, no SFTP yet: see
  [0088](0088-shows-over-the-network.md)).
- programs.md: `sshd`, and the `proto/sshd.l0` library.
- pi5.md: reaching a slideshow card over SSH.
- testing.md: the `sshd` case.

## Log

- 2026-12-28: written, after the slideshow preset began starting the
  network (`gem`, `rng200`, `inet dhcp`), which had left the serial line
  as the only shell. Step 1 done: `proto/sshd.l0`, tested by running
  `ssh.l0`'s client against it on the host with each cipher; the
  server offers a cipher list of its own (`sshd_start_with`), so each
  is tested though the client prefers ChaCha20. Not yet against
  OpenSSH's `ssh`, which step 5's case does.
- 2026-12-28: step 2 done: `proto/sshdauth.l0`. An `authorized_keys`
  line with options lets nothing in, as sshd would otherwise drop the
  options and let the key in whole; six failures end the connection,
  as OpenSSH's MaxAuthTries. The client never asks PK_OK (it signs at
  once), so that answer is tested from requests built by hand; OpenSSH's
  `ssh` asks it first, which step 5 sees.
- 2026-12-28: step 3 done: `proto/sshdchan.l0`, one session a
  connection. pty-req is answered success and kept, though nothing uses
  it yet: with a pty, OpenSSH's `ssh` puts the laptop's terminal in raw
  mode, so step 4's sshd must echo what is typed, edit the line itself
  (as `uart` does) and send `\r\n` for each newline; without one
  (`ssh HOST CMD`, or `ssh -T`) it passes bytes as they are. The
  exit-status goes after every byte held for the client's window.
- 2026-12-28: steps 4 and 5 done: `/sbin/sshd`, its connections' pure
  part `conn.l0` (tested by `ssh.l0`'s client against it), and the e2e
  case `sshd`, in which OpenSSH 10.6's `ssh` on the host logs in through
  QEMU's forward, runs commands, gets their exit status, types to a
  shell on a pty, is refused another key, and reboots the board; three
  runs passed. `sshkey.l0` gained `ssh_key_text`, OpenSSH's private key
  file written, the same as ssh-keygen's byte for byte, for the host key
  sshd makes when there is none. Tried by hand with none staged: on the
  initramfs, which cannot be written, sshd warns and uses it for the
  run. On the Pi 5 a key made on the system volume is kept.
- 2026-12-28: step 6 done: `pi5/etc/system` starts `sshd` after `ntp`,
  `pi5/show/system` after `inet dhcp`; the catalog knows `sshd [PORT]`
  (PORT a number), after `inet`. `make ssh-etc` takes `AUTHORIZED=PATH`,
  staged as `/etc/ssh/authorized_keys`, which `tools/mkrelease` leaves
  out of a release as it does the private key: a release's
  authorized_keys would let its builder into every board installing it.
- 2026-12-28: sshd exited on a Pi 5 before DHCP gave inet an address:
  `inet_open` waits only 5 s. It now waits for inet as long as it takes,
  and says so once; the e2e case starts inet 8 s after sshd.
- 2026-12-28: on a Pi 5 running the desktop preset, OpenSSH 10.6's `ssh`
  from a PC on its network logs in by key. The login and `echo hello`
  took 131, 141 and 139 ms, `exit 3` gave 3, and `dmesg`, `ps`, `ls` and
  `cat` ran; sshd had waited for DHCP's address, as above. The last
  step stays open: no slideshow was playing, and `startup revert` over
  SSH is untried.
