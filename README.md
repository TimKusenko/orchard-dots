# Orchard

[Deutsch](README.de.md)

Orchard is a desktop setup (dotfiles) for Arch Linux with [Hyprland](https://hypr.land). It builds on the [Caelestia shell](https://github.com/caelestia-dots/shell) and adds a calm look inspired by macOS, a menu bar, a dock, desktop icons, an app picker and scripts for backup and restore.

## Status

**Early stage.** So far Orchard has only been tested with automated tests on macOS, not on a real Arch machine. Expect rough edges and try it on a machine you can afford to set up again.

Known limits:

- The Apple colour scheme uses an absolute path as its scheme name. The Caelestia CLI does not document this, so a future version could break it.
- After an installation from a text console, the window borders only get the new colours once you run `~/.local/bin/orchard-style apple` inside the desktop.
- Uninstalling does not restore files that the Caelestia CLI generates itself (such as colours for GTK, Qt and terminals) byte for byte.
- The menu bar, dock, carousel and the switch to Serpantinum have only been tried with stand-ins, never inside a running Hyprland.
- There are no screenshots yet.

## Features

- **Caelestia as the base:** a fork of the Caelestia shell v2.6.0 with its bar, launcher, dashboard and settings.
- **Apple style:** Inter font, round corners, glass, animations without overshoot, light and dark colours, three performance levels.
- **Menu bar and dock:** a bar at the top with menu, window title, workspaces, tray icons and clock, and a dock with magnification.
- **Wallpaper carousel:** browse your images full screen, with transitions adapted from Serpantinum.
- **Serpantinum on demand:** `orchard-shell` switches to the original Serpantinum shell and back.
- **Settings page:** "Orchard" in the settings window, for the bar, dock, transitions and icons.
- **Desktop icons:** the content of `~/Desktop` on the wallpaper.
- **App picker:** choose from 19 apps and install them in one go.
- **Wallpapers:** downloads the Serpantinum collection and verifies its checksum.
- **Way back:** a full backup of `~/.config` before every installation, and a reset script that also works in the text console.
- **English and German:** the scripts follow your system language. `ORCHARD_LANG=en` or `ORCHARD_LANG=de` overrides it. Code comments and some file names are German.

## Requirements

- Arch Linux, already running. Starting from scratch? See [Installing Arch from scratch](docs/arch-installation.md) (in German).
- A normal user with `sudo`. The scripts refuse to run as root.
- `git` and `curl`: `sudo pacman -S --needed git curl`
- [`yay`](https://github.com/Jguer/yay) if Caelestia is not installed yet. The installer tells you how to set it up.
- An internet connection. The wallpapers need about 190 MB of download and more free space for unpacking.

## Installation

Run this in a terminal as a normal user:

```
bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimKusenko/orchard-dots/main/install.sh)"
```

If you prefer to read the code first, clone it, do a dry run and then install:

```
git clone https://github.com/TimKusenko/orchard-dots.git ~/.local/share/orchard-dots
bash ~/.local/share/orchard-dots/install.sh --dry-run
bash ~/.local/share/orchard-dots/install.sh
```

Afterwards log out and back in. If you installed from a text console, run `~/.local/bin/orchard-style apple` once inside the desktop.

### What the installer does

1. It shows the packages and files involved and asks `Continue? [y/N]`.
2. It backs up `~/.config` and your shell startup files (`~/.bashrc`, `~/.bash_profile`, `~/.profile`, `~/.zshrc`) as an archive in `~/.local/share/orchard-dots-backup/`.
3. It installs missing packages: `openssh`, `rsync`, `jq` and `inter-font` with `sudo pacman`, `caelestia-cli` and `caelestia-shell` with `yay`.
4. It runs `caelestia install` if Caelestia is not set up yet or the last attempt was interrupted. This also installs and themes Firefox.
5. It copies the shell, the settings and the tools to `~/.config/quickshell/caelestia/`, `~/.config/caelestia/` and `~/.local/bin/`. Files it replaces are backed up once more.
6. It applies the `apple` style the first time.
7. It offers the app picker. Enter means no apps.
8. It downloads the wallpapers to `~/Pictures/Wallpapers/serpantinum`.

About the backups:

- The first one (`komplett-ursprung-<time>.tar.gz`) holds the state before Orchard and is never deleted. Of the later ones (`komplett-<time>.tar.gz`) the three newest stay.
- Profiles of Chromium, Google Chrome, Brave and Firefox in `~/.config` and cache folders are left out because of their size. Newer Firefox versions keep new profiles in `~/.config/mozilla`. A reset keeps your current browser profiles. If an older backup does contain one, the reset restores it and tells you where your current one is.
- `caelestia install` replaces `user.js` and `chrome/userChrome.css` in your Firefox profiles. The installer first copies yours to `firefox-<time>/` in the backup folder. A reset does not put them back by itself; copy them back by hand.
- `caelestia install` also keeps its own copy of `~/.config` in `~/.config.bak`. Orchard does not remove it. It can be large and contain browser profiles.
- If `~/.config` is a link, the installer stops. For linked folders inside it, only the link is backed up, and the installer lists them.
- The backups can contain private data from your settings. Only your user can read the backup folder. Do not share its content.

### Options

| Option | Meaning |
|--------|---------|
| `--dry-run` | only show what would happen |
| `--yes` | do not ask for confirmation; installs apps only together with `--apps` |
| `--no-wallpapers` | skip the wallpapers |
| `--apps firefox,chrome` | install these apps without the menu; stops before any change if a name is unknown |
| `--no-apps` | do not offer any apps |
| `--style apple` | apply the style even if it is already active or was turned off |
| `--no-style` | do not change the look |
| `--help` | show the help |

With the one-line command, options go after the extra word `install.sh`. Without that word, bash would swallow the first option:

```
bash -c "$(curl -fsSL https://raw.githubusercontent.com/TimKusenko/orchard-dots/main/install.sh)" install.sh --dry-run
```

This dry run still downloads Orchard itself to `~/.local/share/orchard-dots` (or updates it there). Nothing else changes.

## Apple style

`orchard-style` changes settings and colours only, no code.

```
~/.local/bin/orchard-style apple                     # keeps the current light or dark setting
~/.local/bin/orchard-style apple --light             # or --dark
~/.local/bin/orchard-style apple --performance low   # or normal, high
~/.local/bin/orchard-style default                   # back to the state before the style
~/.local/bin/orchard-style --list                    # available styles and the active one
```

| Level | Glass and blur | Shadows | Animations |
|-------|----------------|---------|------------|
| `low` | off | off | half the duration |
| `normal` (default) | glass, small blur (2 passes) | small | 0.8 times the duration |
| `high` | more transparent, 3 passes | large | 0.8 times the duration |

Choose `low` on older machines or if animations stutter.

- In `shell.json` and `shell-tokens.json` the style only sets its own keys. If you change one of them yourself, your value stays until you run `orchard-style apple` again.
- `hypr-vars.lua` is only replaced if it has none of your own content. Otherwise the script tells you what to change by hand.
- `default` restores these files exactly as they were. Your changes since then are saved to `~/.local/share/orchard-dots-backup/stil-<time>/`.
- A new wallpaper does not change the Apple colours. For colours that match the image, run `caelestia scheme set -n dynamic`.
- You can pick other colour schemes in the launcher. `apple` is not in that list; `orchard-style apple` brings it back.

## Menu bar, dock and settings

- **Menu bar:** the fruit symbol on the left opens a menu with settings, all apps, wallpaper, lock and log out. The icons on the right open Caelestia's panels. Scrolling on the speaker changes the volume.
- **Dock:** a click starts the app or brings its window to the front. A right click pins or unpins it and closes windows. Apps that are not installed do not show up.
- **Settings:** open the menu, choose "System settings …" and then the page "Orchard". Changes apply at once and are saved in `~/.config/caelestia/orchard.json`.

```json
{
  "desktopIcons": {"enabled": true, "path": "~/Desktop", "iconSize": 56, "showHidden": false},
  "topBar": {"enabled": true, "height": 30, "showTitle": true, "showWorkspaces": true, "showTray": true, "showSeconds": false},
  "dock": {"enabled": true, "iconSize": 44, "magnification": true, "autoHide": false, "showRunning": true, "pinned": ["thunar", "firefox", "google-chrome", "chromium", "foot"]},
  "wallpaper": {"transition": "circle", "duration": 900}
}
```

These are the default values. Missing keys use them too. `transition` can be `caelestia`, `random`, `fade`, `split`, `circle`, `wipe`, `paint`, `wave`, `blinds`, `clock`, `hexagon` or `ink`.

The Apple style hides Caelestia's bar on the left, because the menu bar replaces it. If you updated from an older version and still see both, turn it off on the settings page ("Caelestia bar on the left").

## Serpantinum

```
~/.local/bin/orchard-shell serpantinum   # switch to Serpantinum
~/.local/bin/orchard-shell caelestia     # back to Orchard
~/.local/bin/orchard-shell status
~/.local/bin/orchard-shell remove        # delete the download
```

This runs the original [Serpantinum](https://github.com/ilyamiro/serpantinum) v2.7.4 with its own bar, dock, launcher, widgets, lock screen, settings and keybinds **instead of** Caelestia. Only one of the two runs at a time, which saves memory. The menu in the menu bar has the same entry.

- The first time, it asks and then downloads about 100 MB (about 280 MB on disk) plus missing packages from the Arch repos. The version is fixed and its checksums are verified. Serpantinum's own installer and updater never run. This needs an x86_64 machine.
- **Back to Orchard: Super+Ctrl+Alt+O.** From the text console, `orchard-shell caelestia` works too.
- The choice stays after the next login. If Serpantinum does not start, Orchard comes back by itself. The log is `~/.local/state/orchard/serpantinum.log`.
- Orchard uses `foot` as the terminal and `thunar` as the file manager there. Super+H opens Serpantinum's settings, Super+D its launcher. Its settings are in `~/.config/serpantinum/` and are never overwritten.
- `~/.config/hypr/` is not touched. Serpantinum's keybinds only apply until you switch back or Hyprland reloads its configuration. If they are gone, run `orchard-shell serpantinum` again.
- Serpantinum's weather looks up your approximate location from your IP address.

## Apps

`orchard-apps` shows a menu with browsers, chat, media, office and other apps and installs your choice. Packages from the Arch repos come through `sudo pacman`, packages from the AUR through `yay`.

```
~/.local/bin/orchard-apps                         # menu
~/.local/bin/orchard-apps --list                  # show all apps
~/.local/bin/orchard-apps --apps firefox,chrome   # without the menu
~/.local/bin/orchard-apps --apps firefox --dry-run
```

`--yes` keeps pacman and yay from asking. The list is in `packages/apps.txt`.

## Wallpapers

`orchard-wallpapers` downloads the Serpantinum wallpapers from the latest release of [ilyamiro/shell-wallpapers](https://github.com/ilyamiro/shell-wallpapers), verifies the checksum and copies only new images.

```
~/.local/bin/orchard-wallpapers                    # to ~/Pictures/Wallpapers/serpantinum
~/.local/bin/orchard-wallpapers --target ~/Images  # another folder
```

Your own images stay as they are. The collection has no licence, so it is never part of this repository, and the rights stay with the authors. To choose a wallpaper, open the carousel from the menu or the dock, or type `>wallpaper` in the launcher.

In the carousel, the arrow keys or the mouse wheel browse, typing searches by name, Enter applies and Esc closes. For a shortcut, add this line to `~/.config/caelestia/hypr-user.lua`:

```lua
hl.bind("SUPER + CTRL + W", hl.dsp.global("caelestia:orchardWallpapers"))
```

## Desktop icons

Orchard shows the content of `~/Desktop` on the wallpaper of the first screen, folders first. A click selects, a double click opens the file with `xdg-open`. New files appear without a restart. Windows always stay above the icons.

The settings are on the page "Orchard" and under `desktopIcons` in [`orchard.json`](#menu-bar-dock-and-settings). `iconSize` can be 16 to 256. `"enabled": false` turns the icons off.

## Customising

| File | What it is for | On updates |
|------|----------------|------------|
| `~/.config/caelestia/shell.json` | settings of the shell; its settings window writes here too | stays |
| `~/.config/caelestia/shell-tokens.json` | sizes and animation curves, created by the style | stays |
| `~/.config/caelestia/hypr-vars.lua` | Hyprland values such as gaps, corners, blur and shadows | stays |
| `~/.config/caelestia/orchard.json` | menu bar, dock, transitions, desktop icons | stays |
| `~/.config/caelestia/hypr-user.lua` | your own Hyprland instructions | stays |
| `~/.config/quickshell/caelestia/` | code of the shell | **replaced** |
| `~/.config/hypr/` | belongs to Caelestia; do not edit | not written by Orchard |

"Stays" means that a normal installation only creates the file if it is missing. Running `orchard-style apple` yourself sets the keys of the style again.

Before a file is overwritten, the installer saves it to `~/.local/share/orchard-dots-backup/<time>/`. To change the shell code permanently, work in your own fork (`shell/`).

## Updating

```
git -C ~/.local/share/orchard-dots pull --ff-only && bash ~/.local/share/orchard-dots/install.sh
```

The one-line command from [Installation](#installation) does the same.

This updates Orchard, not your packages. Caelestia's packages are updated by `yay -Syu`. Orchard is based on Caelestia 2.6.0, and part of it is a plugin that comes from the package. If `pacman -Q caelestia-shell` shows another version, the two may not fit together.

## Resetting and uninstalling

| Goal | Command |
|------|---------|
| Only undo the style | `~/.local/bin/orchard-style default` |
| Remove Orchard, keep Caelestia | `bash ~/.local/share/orchard-dots/uninstall.sh` |
| Delete Serpantinum | `~/.local/bin/orchard-shell remove` (before `uninstall.sh`) |
| Bring back all of `~/.config` from before Orchard | `bash ~/.local/share/orchard-dots-backup/zuruecksetzen.sh` |

**`uninstall.sh`** restores the files that Orchard replaced and removes the ones it added. If a settings file, the shell folder or a tool in `~/.local/bin/` differs from Orchard's version, it is kept in `~/.local/share/orchard-dots-backup/entfernt-<time>/`. Packages, wallpapers and backups stay. `--dry-run` only shows the steps.

**`zuruecksetzen.sh`** ("reset") is the emergency exit. It also works in the text console (Ctrl+Alt+F3) and without the Orchard folder. Close your browser first.

- It restores `~/.config` and the shell startup files. Packages, `~/.local/share` and the login shell stay. To set the login shell back to bash: `chsh -s /bin/bash`.
- It deletes nothing. The current state is renamed to `~/.config.vor-zuruecksetzen-<time>`.
- `--dry-run` lists all backups. `--latest` takes the state before the last installation instead of the original one; it exists from the second installation on. You can also pass the path of a backup. `--yes` skips the question.

## Troubleshooting

| Problem | What helps |
|---------|------------|
| Black screen or the desktop does not start | Ctrl+Alt+F3, log in, then run `zuruecksetzen.sh` as shown above and `reboot` |
| The shell is not running | `caelestia shell -d` |
| Serpantinum does not come up | `~/.local/bin/orchard-shell caelestia`, also from the text console |
| Something looks wrong | `caelestia shell -l \| tail -n 50` shows the log of the shell, `hyprctl configerrors` errors in the Hyprland settings |
| Window borders have the old colours | run `~/.local/bin/orchard-style apple` inside the desktop |
| Animations stutter | `~/.local/bin/orchard-style apple --performance low` |
| `orchard-style: command not found` | use the full path `~/.local/bin/orchard-style` |
| "yay is missing" | run the commands from the message, then start the installer again |
| Installing packages fails | `sudo pacman -Syu`, then try again |
| The wallpapers did not download | run `~/.local/bin/orchard-wallpapers` again later |

If that does not help, please open an [issue](https://github.com/TimKusenko/orchard-dots/issues). Remove private data from logs and screenshots first.

## Contributing

Ideas, bug reports and tests on real hardware are welcome. [CONTRIBUTING.md](CONTRIBUTING.md) explains branches, tests and the live sync. The [test checklist](docs/testing.md) (in German) leads through a test on a real machine.

| Folder | Content |
|--------|---------|
| `shell/` | fork of the Caelestia shell (`git subtree`, v2.6.0) |
| `overlay/` | files for `~/.config/caelestia/` |
| `styles/` | styles for `orchard-style` |
| `home/.local/bin/` | the tools `orchard-apps`, `orchard-shell`, `orchard-style` and `orchard-wallpapers` |
| `packages/` | package list and app list |
| `dev/` | live sync and upstream update |
| `docs/` | Arch installation and test checklist |
| `tests/` | automated tests: `bash tests/run.sh` |

## Roadmap

Planned, not available yet:

- screenshots and fixes from the first tests on real hardware

## License and credits

Copyright (C) 2026 TimKusenko. Orchard is licensed under the [AGPL-3.0](LICENSE). The included Caelestia shell in `shell/` is licensed under the GPL-3.0. All sources and licences are listed in [CREDITS.md](CREDITS.md). Thanks to the authors of [Caelestia](https://github.com/caelestia-dots/shell), [Serpantinum](https://github.com/ilyamiro/serpantinum) and [Inter](https://rsms.me/inter/).

Orchard is an independent project. It is not affiliated with or endorsed by Apple Inc. and its own files contain no fonts, icons or images from Apple. Apple and macOS are trademarks of Apple Inc.
