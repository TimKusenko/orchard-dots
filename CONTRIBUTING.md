# Contributing

Thanks for helping with Orchard. Issues and pull requests are welcome in English or German.

## Ideas and bugs

Open an [issue](https://github.com/TimKusenko/orchard-dots/issues) and choose the template "Wunsch / Feature request" or "Fehler / Bug report". Describe one thing per issue. Remove private data such as names, addresses and tokens from logs and screenshots.

Tests on real hardware help most right now. [docs/testing.md](docs/testing.md) (in German) is the checklist, including how to get back to your old setup.

## Branches

1. Create a small branch from `main` for each issue, for example `issue-12-thicker-bar`.
2. Put the issue number in the commit message, for example `#12 Thicker bar`.
3. Run the tests, then open a pull request with `Closes #12` in the description.

## Rules

- Never write to `~/.config/hypr/`; it belongs to Caelestia.
- Never overwrite the user's settings `shell.json`, `orchard.json`, `hypr-vars.lua` and `hypr-user.lua`. Only `orchard-style` changes some of them, and it keeps a backup. If you change the text of `hypr-vars.lua` or `hypr-user.lua` in `overlay/caelestia/`, add the checksum of the old version to `frueher()` in `install.sh` and `uninstall.sh`, and for `hypr-vars.lua` also in `orchard-style`.
- Every script message needs German and English text: `msg "deutsch" "english"`. A test checks this.
- No personal data in files: no real names, home paths, host names, e-mail addresses or keys. A test looks for common patterns. Use placeholders such as `/home/user` and `name@example.org`.
- List code from other projects in [CREDITS.md](CREDITS.md) with source and licence. Do not add images or fonts without a licence.

## Tests

```
bash tests/run.sh
```

This runs every `tests/*_test.sh` and, if installed, `shellcheck`. The tests only use temporary folders. So far they have only been run on macOS. You need `git`, `jq` and `rsync`; `qmllint` is optional. `shell/` is upstream code and is not checked by `shellcheck`.

## Live sync

`dev/sync.sh` copies your working copy to a test machine over SSH. `ORCHARD_TARGET` is required. It is an SSH alias or `user@host` with a colon at the end. In this example `my-pc` is an alias from `~/.ssh/config`:

```
ORCHARD_TARGET=my-pc: dev/sync.sh --dry-run   # only show what would change
ORCHARD_TARGET=my-pc: dev/sync.sh             # sync once
ORCHARD_TARGET=my-pc: dev/sync.sh --watch     # sync on every change, needs fswatch
```

- The test machine needs `rsync` and a running SSH server, and your SSH key must work without a password prompt.
- `shell/` goes to `~/.config/quickshell/caelestia/`. Files that are not in the repository are deleted there.
- `overlay/caelestia/` goes to `~/.config/caelestia/` and `home/.local/bin/` to `~/.local/bin/`. Nothing is deleted there.
- The sync makes no full backup. The settings files named above are only created if they are missing. If another file in the overlay would replace an existing one, the first sync saves the old one as `<name>.vor-orchard`. On a new test machine, run `install.sh` first.

## Updating Caelestia

`shell/` is a `git subtree` of [caelestia-dots/shell](https://github.com/caelestia-dots/shell). To fetch another version:

```
git remote add caelestia https://github.com/caelestia-dots/shell   # once
dev/upstream-update.sh v2.7.0                                      # example tag
```

The script keeps Orchard's own images in `shell/assets/` and leaves the Caelestia versions out of the history. Do not use `git subtree pull` directly, it would bring them back.

The working tree must be clean. The tag must match the AUR package `caelestia-shell` on the target machine, because the plugin comes from that package. Update the version in [CREDITS.md](CREDITS.md) and both README files as well.

## Licence

Contributions are published under the [AGPL-3.0](LICENSE). Changes to existing Caelestia files in `shell/` stay under the GPL-3.0.
