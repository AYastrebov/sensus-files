# Changes

Each version says what it was tried on: a car with its IHU version, or the simulator only.

## 0.1.1-beta, 2026-12-27

Simulator only.

- GIF and BMP are no longer shown as pictures: the readers of the unit's Qt 5.1.0 are older than the mending of CVE-2015-1860 and CVE-2015-1858. JPEG and PNG stay.
- A USB stick gets only what is new in the log every ten seconds, not the whole log again: writing it all held the thread that draws.
- The app is in a repository of its own, and its view program is the kit's (`kit/host/tile.cpp`), the same for Stopwatch, Files and NES Player. What it does is the same.

## 0.1.0-beta and before

In [sensus-slint](https://github.com/AYastrebov/sensus-slint), at the tag `files-0.1.0-beta` and the ones before it. Simulator only.
