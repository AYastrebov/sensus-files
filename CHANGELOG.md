# Changes

Each version says what it was tried on: a car with its IHU version, or the simulator only.

## 0.1.5, 2026-12-31

The same program as 0.1.5-beta with a new version number, made stable by the maintainer's decision. **No report from a car yet names a version after 0.1.2-beta**, which ran in one, an IHU 3.2.
New since 0.1.2: the look and the icon after the unit's own screens, the protection against skipped instructions, and the shared part that talks to the unit. 0.1.2 stays in the store to go back to.

## 0.1.5-beta, 2026-12-30

No car has run this version: tried on a PC only, in a simulator and in an emulation of the head unit.

- Looks and works as before. The part that talks to the unit (disks, sticks, memory, the log) now comes from code that this app shares with others, and is new here: this version is to find out whether it does well in a car.
- If the app fails, its log says where in the program, and no longer the message, which could hold the name of a file.

## 0.1.4-beta, 2026-12-30

No car has run this version: tried on a PC only, in a simulator and in an emulation of the head unit.

- A new look, made after the unit's own screens: black with fine lines, shaded rows and buttons, white line drawings, and blue for what is chosen. **Delete** is still red. Where things are and what they do is the same.
- A new icon: a white line drawing, as the unit's own.
- Long lists show how far they are scrolled.

## 0.1.3-beta, 2026-12-30

No car has run this version: tried on a PC only, in a simulator and in an emulation of the head unit.

- Protected against a fault of the unit's own system, which can make an app skip a few instructions after a system call. It closed NES Player in the emulator; whether it happens in a car is not known. The program is a little larger for it.

## 0.1.2, 2026-12-29

The first stable version. **0.1.2-beta ran in one car, an IHU 3.2.** What the app does is the same; one thing is new since then, and has run in the simulator only in this app:

- The log says which unit it is, an IHU 3.0 or one of the 3.2's kind, by the display driver in its Windows.

Known: a picture on a USB stick, or in the unit's own folders, may say "This picture cannot be shown", because the unit's Qt opens files only in some folders. Copy it to **My files** and open it there.

## 0.1.2-beta, 2026-12-27

Simulator only when it came out; it has run in a car since (IHU 3.2).

- Whole folders, chosen volumes and all that the app can read go to a USB stick (**Folder to USB**, **Copy to USB** in Places, **Copy root**), and **Tree to USB** writes a list of the unit's whole folder tree, `Files-tree.jsonl`.
  By Lucas Sacramento, from the versions 0.1.1 and 0.1.4 of [his fork](https://github.com/sakramentas/sensus-apps/tree/files-replace). Changed here: folders more than 64 deep are left out and counted, as everywhere else in the app;
  the list does not go into links to other places; a file that the stick refuses is left out and the copy goes on, unless the stick is full or gone.
- With a stick chosen for a copy, a refresh of the places no longer closes the question when the sticks are the same.

## 0.1.1-beta, 2026-12-27

Simulator only.

- GIF and BMP are no longer shown as pictures: the readers of the unit's Qt 5.1.0 are older than the mending of CVE-2015-1860 and CVE-2015-1858. JPEG and PNG stay.
- A USB stick gets only what is new in the log every ten seconds, not the whole log again: writing it all held the thread that draws.
- The app is in a repository of its own, and its view program is the kit's (`kit/host/tile.cpp`), the same for Stopwatch, Files and NES Player. What it does is the same.

## 0.1.0-beta and before

In [sensus-slint](https://github.com/AYastrebov/sensus-slint), at the tag `files-0.1.0-beta` and the ones before it. Simulator only.
