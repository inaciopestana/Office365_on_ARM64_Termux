# office/ — installer and launcher for Office 365 (ARM64 hybrid, version 2108)

User guide: [docs/10](../docs/10-install-office.md). How it works: [docs/11](../docs/11-office-internals.md).

| Path | What it is |
|---|---|
| `office365.py` | the `office365` command: installs, adjusts, signs in, opens |
| `dependencies.sh` | Ubuntu packages (root) |
| `first-run.sh` | starts the installation when the desktop opens for the first time |
| `install-odt.sh` | Windows components and Microsoft's Office Deployment Tool |
| `runner.json` | address and SHA-256 of the modified Soda |
| `launcher/` | scripts that open the apps |
| `bridge/` | sign-in bridge from Bottles (**GPL-3.0**), with our changes marked |
| `data/` | our `version.dll`, its test program, `ready.exe` and `ask.exe` ([why](../docs/11-office-internals.md#wine-waiting-for-the-next-app)), `names.so` ([why](../docs/11-office-internals.md#the-first-opening)), `file-dialog` ([what it is](../docs/11-office-internals.md#the-window-that-opens-and-saves-files)) and the symbol font |
| `source/` | source of the DLL, of `ready.exe` and `ask.exe`, of `names.so` and of `file-dialog`, and generator of the font |
| `patches/` | the Wine patches written for versions 2108 and 2105 of Office (LGPL-2.1-or-later, like Wine) |

There are **no Microsoft files here**, and none of Office's files is modified. What was changed belongs to Wine (patches), to
Bottles (bridge) or was written for this project.
