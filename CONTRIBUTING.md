# Contributing

Thanks for helping with Orchard. Issues and pull requests are welcome in English or German.

Open an [issue](https://github.com/TimKusenko/orchard-dots/issues) for ideas and bugs, one thing per issue. Remove names, addresses and tokens from logs and screenshots. Tests on real hardware help most right now; [docs/testing.md](docs/testing.md) (in German) is the checklist.

## Where things are

| Folder | Content |
|--------|---------|
| `orchard/` | the shell (Quickshell/QML): `dienste/` data sources, `bausteine/` controls, `module/` one folder per surface, `standard.json` all defaults |
| `hypr/` | the Hyprland setup; keys are in `orchard/tasten.json` |
| `login/` | the login screen for greetd and its text fallback |
| `bin/` | small commands that go to `~/.local/bin/` |
| `dev/vm/` | Arch test machine in QEMU for Macs with Apple chips |

## Rules

- Every surface can be switched off, and is then not loaded. No animation may run while nothing happens.
- Every option needs a default in `orchard/standard.json` and one line in `orchard/module/einstellungen/Seiten.qml`.
- Every text needs German and English: `Sprache.t("deutsch", "english")` in QML, `msg "deutsch" "english"` in scripts.
- Never overwrite `~/.config/orchard/`; it belongs to the user.
- No personal data in files: no real names, home paths, host names, e-mail addresses or keys.
- List work from other projects in [CREDITS.md](CREDITS.md) with source and licence. No images or fonts without a licence.

## Tests

```
bash tests/run.sh
```

This runs every `tests/*_test.sh` and `shellcheck`. The tests only use temporary folders. You need `git`, `jq`, `lua` and `shellcheck`.

`dev/vm/vm.sh` shows how to try the shell in a real Arch system on a Mac. After changing a file in `orchard/shader/`, run `dev/shader.sh` (needs `qsb`).
