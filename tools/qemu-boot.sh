#!/usr/bin/env bash
# qemu-boot.sh INITRAMFS [KERNEL] -- boots the kernel on QEMU's virt board
# with INITRAMFS as its standard input, as l0 boot does, but with the board's
# serial line on this terminal in both directions, so that what is typed
# reaches the PL011, and the console driver. l0 boot instead gives QEMU
# no input at all. Exits with the kernel's status.
#
# Ctrl-C is a key like any other, sent to the board, where the console
# driver tells the shell; QEMU's own signal handling of it is off. To
# quit QEMU itself, type Ctrl-A then x.
#
# The board has a virtio-gpu, a virtio keyboard, a virtio tablet, and a
# virtio-rng, on modern transports as l0 boot gives them, for the
# virtio-gpu, virtio-input and virtio-rng drivers; the virtio-rng draws
# on the host's /dev/urandom. QEMU_DISPLAY says where the screen is shown, and
# so where keys are typed and the pointer moved: none, the default, shows
# it nowhere; cocoa is a window on macOS.
# QEMU_CPUS, 1 if not set, is how many CPUs the board has: with more than
# one, the kernel runs on CPU 0, and processes on the others.
# The PL031 real-time clock counts UTC, as a Pi 5's does once ntp sets
# it; rtc clock serves the zone the top bar shows it in.
# QEMU_DISK, unset unless given, is a raw disk image the board has as a
# virtio-blk, for the virtio-blk driver; the demo's is build/disk.img.
# QEMU_SD, unset unless given, is a raw image, of a power of 2 bytes, the
# board has as an SD card in a sdhci-pci on PCIe, for pcie and sdhci; the
# demo's is build/sd.img.
# QEMU_GPU, unset unless given, is options for the virtio-gpu, such as
# xres=3840,yres=2160 for a 4K screen, which the desktop draws at scale 2.
# GPU, gl or 2d, 2d if not set, says whether the board's virtio-gpu is the
# GL device, for which the display has GL on (none becomes egl-headless),
# or the plain one. The demo sets it from tools/qemu-gl. The screen tests
# stay on 2d: QEMU's screendump has no surface to read when the scanout is
# a GL texture, as it is on the GL device even for 2D resources.
# QEMU_NET, unset unless given, is the network a virtio-net is on, for
# the virtio-net driver, as -netdev names one without its id: user,
# QEMU's own, at 10.0.2.0/24, or user,tftp=DIR with its TFTP server
# serving DIR at 10.0.2.2. The card's address is 52:54:00:12:34:56.
# QEMU_MONITOR, none unless set, is where QEMU's monitor listens, such as
# unix:PATH,server=on,wait=off for tests/gpu-screen.sh's screendump; and
# QEMU_QMP, unset unless given, where its QMP does, for the tests that
# move the pointer with input-send-event. QEMU_APPEND, unset unless
# given, is the kernel's boot arguments, as -append gives them, such as
# root=UUID to boot from that system volume. QEMU_INPUT=usb gives the
# board a qemu-xhci on PCIe with a USB keyboard and mouse on it, for
# pcie, xhci and usb-hid, in place of the virtio keyboard and tablet.
# QEMU_USB, with QEMU_INPUT=usb, is more devices on that qemu-xhci, words
# separated by spaces: audio, QEMU's usb-audio, a speaker of 16-bit
# stereo at 48 kHz whose sound is dropped, or written to the host's
# file QEMU_AUDIO_WAV if set, for usb-audio, and each more audio a
# speaker more, its sound dropped; tablet, QEMU's
# usb-tablet, which says where the pointer is, so that QEMU's window
# passes the host's mouse on with no grab, as the demo boots, while the
# usb-mouse is left for QMP's relative moves; or VID:PID, in
# hex, a device of this host passed through to the board (usb-host), as
# a Blue Yeti Nano is, 046d:0acf, which needs its /dev/bus/usb node
# writable by this user, and which the host cannot use meanwhile. With
# any, the qemu-xhci has 8 USB 2 ports, not 4, so that none of them is
# put behind a hub.
# QEMU_NO_REBOOT=1 makes a reset of the board, as sh's reboot asks, end
# QEMU with status 0, as l0 boot's -no-reboot does, rather than boot the
# board again: the tests that reboot it use it.
# QEMU_TRACE, unset unless given, is an event of QEMU's to trace, such as
# virtio_gpu_update_cursor, each a line in the file QEMU_TRACE_LOG names:
# how tests/fullscreen.sh sees the pointer, which a screendump leaves out.
#
# The board has its virtualization extension on, as l0 boot gives it, so
# that it is entered at EL2 as the Pi 5 is, and PSCI, which reboot's
# board_reset calls by SMC, answers.
# This copies how l0's virt_boot loads a program's standard input: its
# bytes at 0x50000000 and their count in the word below, which is what the
# board's runtime reads. If l0 changes that, change this with it.
set -eu
initramfs=$1
kernel=${2:-build/kernel.img}
qemu=${L0_QEMU:-qemu-system-aarch64}
display=${QEMU_DISPLAY:-none}
monitor=${QEMU_MONITOR:-none}
qmp=()
if [ -n "${QEMU_QMP:-}" ]; then qmp=(-qmp "$QEMU_QMP"); fi
disk=()
if [ -n "${QEMU_DISK:-}" ]; then
  disk=(-drive "file=$QEMU_DISK,if=none,format=raw,id=disk0" -device virtio-blk-device,drive=disk0)
fi
sd=()
if [ -n "${QEMU_SD:-}" ]; then
  sd=(-device sdhci-pci -drive "file=$QEMU_SD,if=none,format=raw,id=sd0" -device sd-card,drive=sd0)
fi
net=()
if [ -n "${QEMU_NET:-}" ]; then
  net=(-netdev "$QEMU_NET,id=net0" -device virtio-net-device,netdev=net0,mac=52:54:00:12:34:56)
fi
append=()
if [ -n "${QEMU_APPEND:-}" ]; then append=(-append "$QEMU_APPEND"); fi
trace=()
if [ -n "${QEMU_TRACE:-}" ]; then trace=(-trace "$QEMU_TRACE" -D "$QEMU_TRACE_LOG"); fi
noreboot=()
if [ "${QEMU_NO_REBOOT:-}" = 1 ]; then noreboot=(-no-reboot); fi
# The keyboard and pointer: virtio's, or with QEMU_INPUT=usb a USB
# keyboard and mouse on a qemu-xhci, for pcie, xhci and usb-hid.
input=(-device virtio-keyboard-device -device virtio-tablet-device)
if [ "${QEMU_INPUT:-virtio}" = usb ]; then
  # QEMU's xHCI has 4 USB 2 ports unless told; past them QEMU adds a
  # hub of its own, which xhci does not drive, so with more devices it
  # gets 8.
  xhci=qemu-xhci
  if [ -n "${QEMU_USB:-}" ]; then xhci=qemu-xhci,p2=8; fi
  input=(-device "$xhci" -device usb-kbd -device usb-mouse)
  snd=0
  for u in ${QEMU_USB:-}; do
    if [ "$u" = audio ]; then
      # Its sound is dropped, or, with QEMU_AUDIO_WAV, the first's is
      # written to that WAV file on the host, to hear what the board
      # played. Each is a speaker of its own, snd0, snd1 and on.
      if [ -n "${QEMU_AUDIO_WAV:-}" ] && [ "$snd" = 0 ]; then
        input+=(-audiodev "wav,id=snd0,path=$QEMU_AUDIO_WAV" -device usb-audio,audiodev=snd0)
      else
        input+=(-audiodev "none,id=snd$snd" -device "usb-audio,audiodev=snd$snd")
      fi
      snd=$((snd + 1))
    elif [ "$u" = tablet ]; then
      input+=(-device usb-tablet)
    else
      input+=(-device "usb-host,vendorid=0x${u%%:*},productid=0x${u##*:}")
    fi
  done
fi
mode=${GPU:-2d}
if [ "$mode" = gl ]; then
  # virgl: the GL device, and a display that has GL, which none and a
  # window both are given.
  gpudev=virtio-gpu-gl-device
  case $display in
    none) display=egl-headless ;;
    *gl=*) ;;
    *) display="$display,gl=on" ;;
  esac
else
  gpudev=virtio-gpu-device
fi
gpu=$gpudev${QEMU_GPU:+,$QEMU_GPU}
len=$(wc -c < "$initramfs" | tr -d ' ')
exec "$qemu" -M virt,virtualization=on -cpu cortex-a76 -smp "${QEMU_CPUS:-1}" -m 2G -display "$display" -monitor "$monitor" ${qmp[@]+"${qmp[@]}"} \
  -rtc base=utc \
  -global virtio-mmio.force-legacy=false \
  -device "$gpu" "${input[@]}" -device virtio-rng-device \
  ${disk[@]+"${disk[@]}"} \
  ${sd[@]+"${sd[@]}"} \
  ${net[@]+"${net[@]}"} \
  -chardev stdio,id=console,mux=on,signal=off -serial chardev:console -semihosting \
  -device loader,addr=0x4FFFFFF8,data="$len",data-len=8 \
  -device loader,file="$initramfs",addr=0x50000000,force-raw=on \
  ${append[@]+"${append[@]}"} \
  ${noreboot[@]+"${noreboot[@]}"} \
  ${trace[@]+"${trace[@]}"} \
  -kernel "$kernel"
