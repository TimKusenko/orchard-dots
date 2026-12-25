# Credits

Copyright (C) 2026 TimKusenko. Orchard is licensed under the AGPL-3.0, see [LICENSE](LICENSE). The shell in `orchard/` is written from scratch. Work from other projects is listed here.

## Included

| What | Source | Licence |
|------|--------|---------|
| Wallpaper transitions in `orchard/shader/uebergang.frag` | Adapted from [Serpantinum](https://github.com/ilyamiro/serpantinum) 2.7.4, `wallpaper_transition.frag`, © 2026 Illia Miroshnichenko | AGPL-3.0 |
| Emoji names in `orchard/texte/emojis.txt` | Generated from the [Unicode](https://www.unicode.org/license.txt) character names, German words added | Unicode License v3 |

The picture `orchard/bilder/standard.jpg` is Orchard's own.

## Ideas

Orchard takes ideas for its look and features, but no code, from the [Caelestia shell](https://github.com/caelestia-dots/shell), from Serpantinum (picture picker, switches) and from macOS and iOS. It is not connected to any of them. Versions before December 2026 contained a fork of the Caelestia shell; it has been removed.

## Downloaded or installed, not included

- **Wallpapers:** [ilyamiro/shell-wallpapers](https://github.com/ilyamiro/shell-wallpapers) states no licence. The images are therefore not part of this repository. `orchard-bilder` downloads them to the user's machine and verifies the SHA-256 checksum. All rights stay with the authors.
- **[Quickshell](https://quickshell.org)** (LGPL-3.0), **[Hyprland](https://hypr.land)** (BSD-3-Clause), **[greetd](https://git.sr.ht/~kennylevinsen/greetd)** (GPL-3.0) and the other packages in `packages/pacman.txt` come from the Arch repositories.
- **Weather:** [Open-Meteo](https://open-meteo.com) (data CC BY 4.0), asked while the weather is visible: with your place, or with the city of your time zone if you set none. Settings → Overview turns it off.
- **[Typst](https://typst.app)** (Apache-2.0) creates the PDFs, **[kitty](https://sw.kovidgoyal.net/kitty/)** (GPL-3.0) is the terminal.
- **[cava](https://github.com/karlstav/cava)** (MIT) draws the sound bars. **Lyrics:** [LRCLIB](https://lrclib.net) is asked only after you turn it on (Settings → Overview); then title, artist, album and length are sent. **Updates:** the update check (every 12 hours by default, Settings → Updates, “Only by hand” turns it off) asks your Arch mirrors for the package database, the [AUR](https://aur.archlinux.org) for the names of your installed AUR packages (only with yay or paru), [Flathub](https://flathub.org) (only with Flatpak) and GitHub for the newest Orchard version. Your IP address and the time are visible to them. The [Arch news feed](https://archlinux.org/news/) is read only when updates are waiting, switchable off.
- **Only when you start it:** downloading an AI model sends its name to the [Ollama](https://ollama.com) registry; looking up or installing a program in “Get programs” sends the package name to the Arch mirrors, the AUR or Flathub; the music app talks only to the servers and radio stations you add.
- **Assistant engine:** only when you choose it (installer or Settings → Assistant), `orchard-agent` downloads a fixed release of [goose](https://github.com/aaif-goose/goose) (Apache-2.0, © the goose authors, Agentic AI Foundation), checks its SHA-256 and runs it only while there is a task. Orchard's own tools and confirmations stay in charge.
- **Wake word:** only when you turn it on (Settings → Assistant → Start with a wake word), `orchard-weckwort` downloads a fixed release of the [Vosk](https://alphacephei.com/vosk/) library (0.3.45 from PyPI, Apache-2.0, © Alpha Cephei Inc.) and a small Vosk speech model (vosk-model-small-de-0.15 or -en-us-0.15, Apache-2.0) and checks their SHA-256. Recognition runs only on your computer; no audio leaves it.
- **[BlackArch](https://blackarch.org)** packages are only downloaded when you set up the security lab.
- **Fonts:** [Inter](https://rsms.me/inter/) (SIL OFL 1.1) and [Material Symbols](https://github.com/google/material-design-icons) (Apache-2.0), as Arch packages.
