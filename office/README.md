# office/ — installer and launcher for Word, Excel and PowerPoint 2108

User guide: [docs/10](../docs/10-install-office.md). How it works: [docs/11](../docs/11-office-internals.md).

| Path | What it is |
|---|---|
| `office365.py` | the `office365` command: installs, adjusts, signs in, opens |
| `dependencias.sh` | Ubuntu packages (root) |
| `primeira-vez.sh` | starts the installation when the desktop opens for the first time |
| `instala-odt.sh` | Windows components and Microsoft's Office Deployment Tool |
| `runner.json` | address and SHA-256 of the modified Soda |
| `lancador/` | scripts that open the apps |
| `ponte/` | sign-in bridge from Bottles (**GPL-3.0**), with our changes marked |
| `dados/` | our `version.dll`, its test program, and the symbol font |
| `fonte/` | source of the DLL and generator of the font |
| `patches/` | the Wine patches written for Office 2108/2105 (LGPL-2.1-or-later, like Wine) |

There are **no Microsoft files here**, and none of Office's files is modified. What was changed belongs to Wine (patches), to
Bottles (bridge) or was written for this project.
