<div align="center">

<img src="docs/images/icon.png" width="112" alt="">

# Cantina

[![Tests](https://raw.githubusercontent.com/orlifera/cantina/badges/tests.svg)](https://github.com/orlifera/cantina/actions/workflows/tests.yml) [![Core coverage](https://raw.githubusercontent.com/orlifera/cantina/badges/coverage.svg)](#tests) [![Version](https://raw.githubusercontent.com/orlifera/cantina/badges/version.svg)](https://github.com/orlifera/cantina/releases/latest)

**See what your old projects left behind, and move it to the Trash.**

Native Swift, for macOS 26 and later on Apple silicon. Download it from [cantina-mac.netlify.app](https://cantina-mac.netlify.app/).

<img src="docs/images/panel.webp" width="420" alt="The panel: six leftovers with project, kind, age and size, the old ones ticked, and a button that says Move 4.8 GB to Trash">

</div>

*Cantina* is Italian for the *cellar*: where things pile up that you could always get again. It lives in the menu bar and lists the build leftovers under the folders you add: `node_modules`, `.next`, Xcode build folders and the like.

- **Only your folders.** It starts with none. It looks under the ones you add and nowhere else. Xcode's DerivedData is one more tick, off at first.
- **Project, kind, size and age.** The age is when the *project* was last touched, not the leftover. The biggest come first, with the total at the top.
- **Old projects are ticked for you.** A project nobody touched for 14 days starts ticked, the ones you work on do not. The number is a setting.
- **One button, and it is the Trash.** Nothing is ever deleted: until you empty the Trash, you can take it back out.
- **Click a name** to see the project in the Finder.

## What counts as a leftover

A folder with one of these names, and next to it the file that proves it can be made again. Nothing else is ever listed.

| Folder | Only if next to it there is | Made again with |
| --- | --- | --- |
| `node_modules` | `package.json` | `npm install` |
| `.next` | `package.json` | `next build` |
| `.turbo` | `package.json` | the next `turbo` run |
| `.build` | `Package.swift` | `swift build` |
| `build` | `project.yml` or a `*.xcodeproj`, **and** inside it one of `Build`, `ModuleCache.noindex`, `Index.noindex`, `info.plist` | building in Xcode |
| `Pods` | `Podfile` | `pod install` |
| each folder in `~/Library/Developer/Xcode/DerivedData` | the DerivedData tick being on | building in Xcode |

So a folder of yours that just happens to be called `build` is never touched. Names must be spelled exactly so.

The search never goes into a leftover, never follows a link and never lists one, and skips `.git`, `Library`, `.Trash` and hidden folders. It stops six folders below the one you added.

## Before anything moves

Each ticked row is checked again, at that moment: it must still be a real folder, still match the table above, and still sit inside a folder you added. One that changed since the list was made is left alone, and the panel says so. Then it goes to the Trash with the system's own call, the same as dragging it there.

## Install

    brew install xcodegen
    ./scripts/install.sh         # build, sign with your own certificate if you have one, install

## Privacy

No network, no account. Cantina reads the names, sizes and dates of the folders you add. None of it is saved or sent. Its settings are in `~/Library/Application Support/Cantina`.

## Work on it

    ./scripts/build.sh           # the release app, in ./dist
    ./scripts/test.sh
    xcodegen && open Cantina.xcodeproj

Set `CANTINA_DATA=/some/folder` to run with other settings than your own.

`Sources/Core/Cellar.swift` holds the table above, the search and the check before a move, and is covered by `Tests`. The tests build their own small trees in the system's temporary folder and never move anything to the real Trash. `Sources/Services/Engine.swift` runs it all away from the main thread. `swift scripts/icon.swift` draws the icon.

A debug build can try the whole thing, Trash included, on an invented tree that it makes itself under `/private/tmp`:

    CANTINA_DATA=/private/tmp/cantina-data CANTINA_TRIAL=/private/tmp/cantina-trial build/Build/Products/Debug/Cantina.app/Contents/MacOS/Cantina

Push a tag like `v1.0.0` and GitHub builds a release. `scripts/deploy-site.sh` then publishes `site/` with it. A build from `install.sh` contains the name on your certificate, so don't share it.

## Tests

GitHub runs the tests on every push. Core coverage is the share of lines in `Sources/Core`, the app's logic, that they run. Windows and calls to macOS are left out of that number. The run fails if it drops below 100%.

## License

[MIT](LICENSE).
