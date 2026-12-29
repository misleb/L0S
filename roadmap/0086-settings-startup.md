# 0086: Settings' Startup panel: what boot starts, changed safely from inside L0S

Track: Desktop · Status: done · Needs: – · Spec: boot.md, programs.md, pi5.md

## Why

What boot starts is `/etc/system`, and the only way to change it was to
edit the file by hand at a shell, with nothing to check it, nothing kept
to go back to, and a mistake found only at the next boot. A Pi 5 card
switched from the desktop to a slideshow
([pi5.md](../spec/pi5.md#a-card-that-plays-a-slideshow)) is that edit.
Once the show has the screen, the serial line is the only way back.

[0029](0029-settings-app.md) plans Settings with a Boot panel. This goal
is the first part of it that needs none of 0029's Needs: the app with a
single panel, Startup, and a command for the shell. Choosing between
several systems on one card is [0080](0080-card-of-several-systems.md)'s,
and is not this goal's.

## Done when

- Settings, an app in the launcher, has a Startup panel that lists
  `/etc/system`'s lines. In it a line can be moved, removed, added, or
  opened to change its program and arguments. The arguments are checked
  against what the program takes, and the panel explains what each word
  means. A preset can be loaded, and what is wrong with the lines is
  said. Apply writes them, and Revert brings back what started before.
- `startup` at a shell does the same, for a board with no usable
  desktop.
- Neither writes a system that has an error. Each writes `.new`, keeps
  the old file as `.previous`, and renames the new file in. A revert
  can be undone the same way.
- Boot reads the file with the same reader.
- Host tests cover the reader, the catalog, the command's edits, the
  app's view and actions, and its file jobs against the file server's
  answers. The app's scenes are previewed.

## Steps

- [x] `sys/startup.l0`: `/etc/system` as lines, with their comments kept.
      Boot reads the file with it.
- [x] `sys/startup_services.l0`: the catalog of what the system's
      programs take, hold and need, and what is wrong with a system.
- [x] `/bin/startup`, and the presets in `/etc/startup`: `desktop`, and
      on a Pi 5 also `slideshow`.
- [x] Settings, with its Startup panel.

## Spec changes

Moved into boot.md (What starts, Changing what starts, the Apps table),
programs.md (`startup`, `settings`, the two libraries) and pi5.md (the
`slideshow` preset).

## Log

- 2026-12-28: written and done in one change. The catalog was checked
  against each program's own argument parsing. Programs that read no
  arguments take none, and `inet`'s values are checked as addresses.
  Not yet run on a Pi 5.
