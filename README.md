# Files

A file manager for Volvo Sensus head units (IHU). **It has run in one car, an IHU 3.2** (0.1.2-beta; 0.1.2 differs only in a line of its log). No report from a car yet names a later version, 0.1.5 included. Nobody has tried it on a 3.0 or 3.1.

**[A short tour is on its page](https://ayastrebov.github.io/sensus-files/).**

> [!CAUTION]
> Unofficial software can permanently damage a head unit. You use this at your own risk, and only while parked.

| Places | A USB stick | Copy, move, delete |
|---|---|---|
| ![Places](images/files-places.png) | ![A USB stick](images/files-stick.png) | ![Chosen files](images/files-chosen.png) |

| A picture | Copying | Open tile |
|---|---|---|
| ![A picture](images/files-picture.png) | ![Copying](images/files-copy.png) | ![Open tile](images/files-tile.png) |

| The unit to a stick | The question before it | The list of the tree |
|---|---|---|
| ![Copy to USB](images/files-usb.png) | ![Copy root](images/files-root.png) | ![Tree saved](images/files-inventory.png) |

The first row is from the unit's own system in an emulator, the others are from the PC simulator. The files are made up.

- Shows USB sticks and the folders of the unit, with sizes, dates and free space.
- Shows pictures (JPEG and PNG) and the first 64 KB of texts. GIF and BMP are left out: the unit's old Qt reads them with code that has known faults.
- Copies from anywhere to a USB stick or to **My files**, a folder of its own on the unit's hard disk.
- Copies whole folders, chosen volumes or everything it can read to a USB stick, and writes a list of the unit's whole folder tree there.
- Moves, deletes and makes folders **only on USB sticks and in My files**. Everything else is view only: `src/files.rs` refuses it, whatever the page asks.

## How to use it

1. Tap a place, then folders and files, to open them.
2. Tap the circles in front of the files and folders you want, then **Copy**, **Move** or **Delete**.
3. For a copy or move, open the USB stick or **My files**, go to the folder, and tap **Copy here** or **Move here**.

The unit's internal storage to USB: from any folder. USB to internal storage: into **My files** only.

### Whole folders and the unit's tree to a stick

These write to a USB stick only, never to the unit.

- **Folder to USB**, in an open folder: that folder with all below it. For some of its rows, tap their circles, then **Copy to USB**; a file that is open has the button too.
- In **Places**, the circles on the right choose whole volumes for **Copy to USB**. **Apps** has **My files** in it, so only one of the two stays chosen.
- **Copy root**, in **Places**: all that the app can read, with hidden files and empty folders, into a folder `Files-root` on the stick. It asks first. **This has private data in it**, such as what the navigation and the phone book keep, and can take long.
- **Tree to USB**, in **Places**: a list of every folder and file with size, dates and attributes, and nothing of their contents, as `Files-tree.jsonl` at the top of the stick. The names alone can be private.

With two sticks the app asks which one. What is left out is counted and said at the end: files that cannot be read, that change while they are copied or that the stick refuses, links to other places, and folders more than 64 deep.
If you stop, or the stick is full or pulled out, the files that were whole stay, and a root copy keeps the name `Files-root.partial`. Wait for the result before you pull the stick out.

## Good to know

If you stop a copy, the file or folder it was at is taken back; those before it stay.

Nothing is overwritten: a second `Trip.txt` becomes `Trip (2).txt`. A copy is called `NAME.ihupart` until it is whole, so if the unit goes off in the middle, such a file is left: delete it. A move to another volume takes the original away only when
the copy has its full size. On the hard disk 200 MB are always left free for the unit.

If a picture on a USB stick or in the unit's folders says "This picture cannot be shown", copy it to **My files** and open it there: the unit's Qt opens files only in some folders.

There is no renaming, no search, and no turning of photos by what the camera noted: there is a button for that. Pictures over 64 megapixels (12 for PNG and progressive JPEG) are not shown, since the unit's memory is small.
**My files** is `data\files` in the app's folder: updates keep it, but removing the app may delete it.

`qml/` is the page, `src/` the Rust side that does all with the disk in a second thread, and the kit's `kit/host/tile.cpp` the program between them and the unit. The comment at the top of `src/lib.rs` has what they say to each other. The log, in `\HDD3\homebrew\logs\Files` and on a USB stick as `Files.log`, has numbers only, never the name of a file.

## Install

With [Homebrew](https://github.com/aaayd/SPAppstore) on the unit: **Repositories**, **Add repository**, type `AYastrebov/sensus-apps`, **Add**. Then **Apps**, **Files**, **Install**, while parked. It is listed for the IHU 3.2.
For a first try use a stick whose files you have elsewhere too.
The package of each version is also on the [releases](../../releases) page, as the zip that Homebrew takes; there is no file for a USB stick. [What changed in each version](CHANGELOG.md).
Read [what to know first](https://github.com/AYastrebov/sensus-apps#readme), above all with an IHU 3.0 or 3.1.

## Building

On Linux, with clang, lld, llvm, make, rustup, Python 3 and uv. The view program, the build and the simulator are [sensus-kit](https://github.com/AYastrebov/sensus-kit), pinned in `kit/`:

```sh
git clone --recursive https://github.com/AYastrebov/sensus-files
make                               # build/pkg, the package
make test                          # 13 PASS lines, about a minute; ONLY="page logic" for some
make dist                          # the package as a zip
```

The test `page` taps through `qml/main.qml` in the PC's Qt with the real ARM program behind it; its pictures are in `build/test`.
`make shots` makes the pictures above. Icons: `icons/src`, then `icons/draw.py`.

## Licence

[MIT](LICENSE), with [other people's parts](THIRD-PARTY.md).
