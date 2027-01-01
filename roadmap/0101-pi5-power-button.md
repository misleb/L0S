# 0101: The Pi 5's power button

Track: Pi 5 · Status: idea · Needs: – · Spec: pi5.md, devices.md, slideshow.md

## Why

A short press of the board's power button does nothing while L0S runs: no
driver listens for it. Somebody at the board with no keyboard, remote or
shell to hand has only a long press, or the plug, to stop it, and neither
lets anything finish first.

## Done when

- A short press does what the same choice in a menu does, by the same code:
  the slideshow player's Restart or Power off, and the desktop's status
  menu's.
- Files being written are on the card before the board stops or restarts.
- With neither the player nor the desktop running, a press still does it.
- A press is told once, however long the button is held.
- On a board with no such button nothing is said to have failed.

## Known

- Nothing in L0S names the button. The player's menu has Restart already,
  which restarts the board by L0's `board_reset`, and the firmware then
  reads the card again as it does at power-on.

## To be settled

- What one short press does: restart, power off, or open the menu with both.
- Which of the board's pins the button is on, and whether a press comes as
  an interrupt or has to be looked for; and whether L0 has that device's
  registers for a driver, or has to be asked for them.
- Who is told: a program of its own that restarts the board, or the player
  and the desktop, each asked first.

## Steps

To be written.

## Log

- 2026-12-31: written. A short press was seen to do nothing with the player
  running.
