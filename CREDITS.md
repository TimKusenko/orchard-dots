# Credits

Copyright (C) 2026 TimKusenko. Orchard is licensed under the AGPL-3.0, see [LICENSE](LICENSE). Code and data from other projects are listed here with their source and licence.

## Caelestia shell (included)

- Source: https://github.com/caelestia-dots/shell
- Licence: GPL-3.0, text in `shell/LICENSE`
- Included: the complete shell **v2.6.0** as a `git subtree` in `shell/`. Its C++ plugin is installed separately by the AUR package `caelestia-shell`.
- Changed by Orchard: `shell/modules/background/Background.qml` loads the desktop icons. The file stays under the GPL-3.0.
- Added by Orchard under the AGPL-3.0: `shell/modules/background/DesktopIcons.qml` and `shell/services/OrchardConfig.qml`. Section 13 of both licences allows this combination.

The Caelestia shell itself contains these third-party parts:

| Part | Location | Licence |
|------|----------|---------|
| Google Sans Flex | `shell/assets/google-sans-flex/` | SIL Open Font License 1.1 |
| fuzzysort | `shell/utils/scripts/fuzzysort.js` | MIT |
| fzf-for-js | `shell/utils/scripts/fzf.js` | BSD 3-Clause |
| rgbcx | `shell/plugin/3rdparty/rgbcx/` | MIT or public domain |

The images in `shell/assets/` come unchanged from the Caelestia repository, which does not name a separate source or licence for them.

## Caelestia CLI (key names only)

- Source: https://github.com/caelestia-dots/cli, **v1.1.4**, `src/caelestia/data/schemes/caelestia/default/dark.txt`
- Licence: GPL-3.0
- Included: the names of the colour keys in `tests/farbschema-schluessel.txt`, without colour values. The colours in `styles/apple/schemes/` are Orchard's own.

## Serpantinum (no files included yet)

- Source: https://github.com/ilyamiro/serpantinum
- Licence: AGPL-3.0
- Included: nothing so far. Parts of it are planned, see the roadmap in the README.

## Serpantinum wallpapers (downloaded, never included)

- Source: https://github.com/ilyamiro/shell-wallpapers
- Licence: none given. The images are therefore never part of this repository. `orchard-wallpapers` downloads them from the release to the user's machine and verifies the SHA-256 checksum. All rights stay with the authors.

## Inter (installed as a package, not included)

- Source: https://rsms.me/inter/ by Rasmus Andersson
- Licence: SIL Open Font License 1.1
- The font comes from the Arch package `inter-font`.

Orchard's own files contain no fonts, icons or images from Apple.
