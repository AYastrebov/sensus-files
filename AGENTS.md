# Files

A tile app for Volvo Sensus head units (IHU): Windows CE 7 on ARM, Qt 5.1.0, 768x1024 portrait. PackageID `0x000000BA`: never change it.
**Read `kit/AGENTS.md` first**: the kit (`kit/`, a pinned submodule of sensus-kit) has the view program, the build, the simulator, and the rules that keep a unit working. They hold here.

## Layout

- `qml/main.qml`: the page. `import QtQuick 2.0` and ES5 only. `Button.qml` here replaces the kit's. The look follows the unit's own screens: `icons/draw.py` draws the icons and the surfaces (`pics/plate*`, `row*`, `lines`, `shade`), each as high as what it is for; only the width may be stretched, or the fine lines blur.
- `host/`: the program's side, if any: `page.def` names the page's signals and the function for each; `*.c` and `*.cpp` have those functions and the moments of `kit/host/tile.h` (`on_start`, `on_beat`, ...).
- `app.conf`: name, ID and version, for the manifest and the program.
- `tests/run.py`: the program in the simulator and the page in the PC's Qt, with `kit/sim/ihu_app.py`.
- `site/page.json`: the texts and pictures of the landing page, which `kit/tools/ihu-site.py` makes with `app.conf` and GitHub serves on each push to `main` (`.github/workflows/pages.yml`). `make site` makes it in `build/site`. Keep it true to the README: what it does, and what has run in a car.
- `src/`: the Rust side, which does all that touches files in a second thread; the comment at the top of `src/lib.rs` has what it and the page say to each other. `src/lib.rs` takes `kit/rust/unit.rs` by its path, so `kit/` must be there even with `KIT=`.
- `host/glue.c`: between the kit's `tile.cpp` and the Rust side.
- **Only `\\UH*` and its own folder may ever be changed**: `Rules` in `src/files.rs` decides that, and the tests `where_things_may_change` and `nothing_of_the_unit_is_touched` must stay.
- Copies to a stick of whole folders, volumes and the root (`What::Usb`) and the list of the tree (`src/inventory.rs`, `What::Tree`) write to a stick's top only. They leave out what is more than `DEEPEST` deep and what is a link (0x400), and go on after a file that fails unless the stick is full or gone: the tests `usb_*`, `inventory_*` and `a_link_to_another_place_is_not_entered` must stay. They came from Lucas Sacramento's fork (`sakramentas/sensus-apps`); its paste into the unit's own folders (0.1.6 there) breaks the rule above and is not taken.
- No old reserved word (`long`, `int`, `final`, ...) as a name in QML: the unit's Qt then does not load the page, the PC's does. The test `words` looks for them.
- GIF and BMP are never given to Qt: its readers in 5.1.0 have known faults. The test in `tests/files.rs` must stay.
- `make shots` makes the pictures of the README: copy `build/shots/*.png` to `images/`.
- `kit/`: never edit it here. Change the kit in its own repository, then move the pin: `git -C kit fetch && git -C kit checkout <commit> && git add kit`.

## Build and test

```sh
git submodule update --init      # once per clone
make test                        # 13 PASS lines; ONLY="..." for some; pictures in build/test
make test KIT=../sensus-kit      # against a kit that is being changed
make run                         # by hand in the simulator
```

A pass says nothing about a car: say "simulator only" of a version until somebody reports a run in a car, with the IHU version.

## Release

`kit/skills/sensus-kit/scripts/release.py` has the steps and checks them: version in `app.conf`, `CHANGELOG.md`, tests, a tag `v<VersionName>`, the package. Ask the maintainer before a tag is pushed or a package goes to the store.
Versions up to 0.1.0-beta were made in `sensus-slint` and have their tags there (`files-<version>`); the first one from here is the next.
