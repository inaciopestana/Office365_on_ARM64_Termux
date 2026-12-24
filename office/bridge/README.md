# Sign-in bridge (identity bridge) — from Bottles

These are parts of **[Bottles](https://github.com/bottlesdevs/Bottles)**, copyright 2026 mirkobrombin and contributors, licensed under the
**GNU GPL version 3** ([COPYING.md](COPYING.md)). The bridge lets Wine/Soda programs sign in to a Microsoft account through the system
browser, keeping the account in the Linux keyring. All credit for its design goes to the Bottles project.

| File | Origin |
|---|---|
| `bottles/backend/identity.py`, `identity_ui.py` | Bottles 67.11, commit `c8bd8050`, **modified in December 2026** ([what changed](identity-office365.diff)) |
| `bottles/backend/globals.py`, `logger.py`, `utils/proc.py` | written here: minimal stand-ins so the two files run without the rest of Bottles |

The reasons for each change are in [docs/11](../../docs/11-office-internals.md). Two of them would help any Bottles user: a listen queue longer than 4, and
not writing backslashes (`ensure_ascii=False`) to a gnome-keyring vault without a password.

If you already use Bottles, nothing here touches your installation: this copy lives in `~/.local/share/office365/bridge`.
