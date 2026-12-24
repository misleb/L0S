# 0072: `hvs`'s display lists pinned by tests, and its bring-up in a file of its own

Track: Display · Status: done · Needs: – · Spec: programs.md

## Why

`hvs.l0` holds two things: how the Pi 5's display is brought up, and the
desktop's driver that is served once it is. Showing photographs full
screen there needs the first and not the second, whether the desktop's
driver learns to do it or another front end does, and today neither can
be changed or read without the other.

The words `hvs` writes to the HVS are what the screen shows, and no
emulator runs them. Before any of that code moves or grows, tests on the
host have to say what those words are, so that a change to the desktop's
picture is seen without a board.

## Done when

- The exact words `hvs` writes for eleven everyday screens, on both HVS
  layouts (C0 and D0), are pinned by host tests.
- The bring-up is in `bringup.l0`, and `hvs.l0` keeps the desktop's front
  end, which the bring-up hands the hardware to by `serve_from`.
- Nothing `hvs` does changes: the pinned words are the same before and
  after, and so is every function of the program but `started`.
- `make check` passes with no new copy warning, and `make test` and
  `make e2e` pass.
- The desktop comes up on a Pi 5 with the code as merged.

## Steps

- [x] **The lists pinned**, `lists_test.l0`: the wallpaper alone and
  under a window, a desktop with a window and the pointer, a rounded
  window, windows off the screen's edges, a ring, a 4K screen whole and
  cut, UPM kept from the list shown, and a screen too wide for the line
  memory.
- [x] **The bring-up moved**, unchanged and in order, into `bringup.l0`:
  the stages, the firmware's guard, the IOMMU's setup and the writing of
  lists.
- [x] **A Pi 5 booted** with the merged code, the desktop shown.

## Spec changes

- programs.md: `bringup.l0` among `hvs`'s files. (In.)

## Log

- 2026-12-16: steps 1 and 2 offered as misleb/L0S pull request 1, one
  commit each. All 209 of `hvs`'s tests passed there, `make check` gave
  the same two warnings as before, and the program's LLVM IR had the
  same 1,587 functions, each the same but `started`. The code had run on
  a Pi 5 as part of a larger series, not as offered.
- 2026-12-23: written, after the pull request, which had no goal, and
  added to it. Every suite run on a Mac over `main` at `418e9ce` and
  over this, and compared: this adds its 11 tests, all passing, and no
  failure of its own. The kernel and every program but `hvs` build to
  the same bytes as `main`'s. What fails there on both: three of the
  API proxy's tests and `agent_build`, on a host with no `bwrap`, and
  `ssh` and `gpu-screen`, whose scripts assume Linux, as `e2e.sh`'s
  `grep -Z` does, which was worked around. `args`, `kill` and
  `virtio-gpu` failed in some runs and passed in others, on the same
  programs. `fs_test`'s `test_write_big_volume` was left out,
  as it takes more memory than the Mac has.
- 2026-12-23: done. Merged as `efc1904`, and that tree booted on a Pi 5
  of 8 GB from a card of `make pi5-card PI5_RAM_GB=8
  PI5_CONFIG=uart_2ndstage=1`'s files: `hvs` drove the monitor at
  1920x1080 at 60 Hz, `wm` started with its 10 apps, and the user moved
  the pointer and opened the launcher. Every change was shown, 25 of 25
  at frame 15000. Two gaps between ends of frame were said, 209 and 142
  ms, a kind 0038 saw before this. HDMI sound did not start: the
  firmware had left M2MC off, and `hvs` brings it up only to set a
  mode, which it had no need to, the monitor's own being the 1920x1080
  the firmware had set. That is no part of this goal, whose change does
  not reach it.
