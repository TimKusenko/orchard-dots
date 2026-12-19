# Credits

Copyright (C) 2026 TimKusenko. Orchard is licensed under the AGPL-3.0, see [LICENSE](LICENSE). Code and data from other projects are listed here with their source and licence.

## Caelestia shell (included)

- Source: https://github.com/caelestia-dots/shell
- Licence: GPL-3.0, text in `shell/LICENSE`
- Included: the shell **v2.6.0**, without four of its images, as a `git subtree` in `shell/`. Its C++ plugin is installed separately by the AUR package `caelestia-shell`.
- Changed by Orchard, still under the GPL-3.0: `shell/shell.qml`, `shell/components/widgets/WallpaperImpl.qml` and, in `shell/modules/`, `background/Background.qml`, `drawers/ContentWindow.qml`, `drawers/Exclusions.qml`, `nexus/PageRegistry.qml` and `nexus/PageCompRegistry.qml`. They load Orchard's parts, leave room for them and play the wallpaper transitions.
- Added by Orchard under the AGPL-3.0: `shell/modules/orchard/` (menu bar, dock, carousel, menus), `shell/modules/nexus/pages/OrchardPage.qml`, `shell/modules/background/DesktopIcons.qml`, `shell/services/OrchardConfig.qml` and `shell/assets/shaders/`. Section 13 of both licences allows this combination.

The Caelestia shell itself contains these third-party parts:

| Part | Location | Licence |
|------|----------|---------|
| Google Sans Flex | `shell/assets/google-sans-flex/` | SIL Open Font License 1.1 |
| fuzzysort | `shell/utils/scripts/fuzzysort.js` | MIT |
| fzf-for-js | `shell/utils/scripts/fzf.js` | BSD 3-Clause |
| rgbcx | `shell/plugin/3rdparty/rgbcx/` | MIT or public domain |

Four images in `shell/assets/` are **not** from Caelestia: `wallpaper.webp`, `bongocat.gif`, `kurukuru.gif` and `dino.png`. The Caelestia repository names no source or licence for its own versions, so Orchard replaces them with its own drawings under the AGPL-3.0. Only the file names stayed, because the installed Caelestia plugin expects them. The Caelestia logo `logo.svg` is unchanged.

## Caelestia CLI (key names only)

- Source: https://github.com/caelestia-dots/cli, **v1.1.4**, `src/caelestia/data/schemes/caelestia/default/dark.txt`
- Licence: GPL-3.0
- Included: the names of the colour keys in `tests/farbschema-schluessel.txt`, without colour values. The colours in `styles/apple/schemes/` are Orchard's own.

## Serpantinum (one shader adapted, the shell is downloaded)

- Source: https://github.com/ilyamiro/serpantinum
- Licence: AGPL-3.0
- Included: `shell/assets/shaders/orchard-transition.frag` (and its compiled `.qsb`) is adapted from Serpantinum's `wallpaper_transition.frag`. The wallpaper carousel in `shell/modules/orchard/Carousel.qml` follows the idea of its wallpaper picker, with its own code.
- Downloaded, never included: `orchard-shell` fetches Serpantinum **v2.7.4** and its helper programs [serpantinum-core](https://github.com/ilyamiro/serpantinum-core) 0.12.0, [serpantinum-audio](https://github.com/ilyamiro/serpantinum-audio) 0.4.2 and [serpantinum-gamma](https://github.com/ilyamiro/serpantinum-gamma) 0.7.1 (all AGPL-3.0) from their GitHub pages, and checks the commit and the SHA-256 checksums.

## Serpantinum wallpapers (downloaded, never included)

- Source: https://github.com/ilyamiro/shell-wallpapers
- Licence: none given. The images are therefore never part of this repository. `orchard-wallpapers` downloads them from the release to the user's machine and verifies the SHA-256 checksum. All rights stay with the authors.

## Inter (installed as a package, not included)

- Source: https://rsms.me/inter/ by Rasmus Andersson
- Licence: SIL Open Font License 1.1
- The font comes from the Arch package `inter-font`.

Orchard's own files contain no fonts, icons or images from Apple.
