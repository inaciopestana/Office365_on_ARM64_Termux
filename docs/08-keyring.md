# 08 — Keyring (gnome-keyring / Secret Service)

> **Status: partly open.** The known facts about the keyring's behavior are recorded. **Still to document: the
> installation and unlocking of the keyring in the chroot** (packages, how `gnome-keyring-daemon` starts in the
> session, whether there is a password) — it was not in the records available.

## What the apps menu does about it

When you install `chrome` or `claude` with `ubuntu-chroot.sh apps` ([04](04-desktop-xfce-termux-x11.md)), it installs `gnome-keyring` and
`libsecret-1-0` **if they are missing** (nothing is changed on a system that already has them). **Not done / not verified:** that
`gnome-keyring-daemon` is started and unlocked in the XFCE session, and how the first password prompt behaves — that is the part
still to document.

## What is known

- The keyring is used by applications through the Secret Service (libsecret): Chrome (passwords/keys) and, in part 2,
  the Bottles *identity bridge* for the Microsoft account used by Office.
- **Chrome must be opened with the exact command** in [07](07-chrome-and-claude.md); opening it any other way
  (default browser, `xdg-open`) uses a different session environment and **breaks the keys** Chrome stored.
- The session environment (`DBUS_SESSION_BUS_ADDRESS`, `DISPLAY`) comes from `start-desktop`'s
  `dbus-launch --exit-with-session startxfce4`. Programs launched outside that session do not see the same keyring.
- **gnome-keyring vault without a password** (a plain-text `.keyring` file): it **cannot re-read values that contain a
  backslash `\`** — the value comes back empty (0 bytes) when the file is re-read. Reproduced off the tablet with
  gnome-keyring 46.1: a text vault loses it, a password-protected vault does not. Anything that stores JSON with
  `\uXXXX` escapes (accented characters) is affected; writing JSON with `ensure_ascii=False` avoids the backslash.
  (This showed up in part 2: the Microsoft account disappearing from the vault.)
- Benign message in the desktop start logs: `No GPG agent found` / `No SSH authentication agent found`.

## Open

- [ ] Installed packages (`gnome-keyring`, `libsecret-tools`, `dbus-x11`, …) and how the daemon is started/unlocked in the XFCE session.
- [ ] Vault with or without a password; where the file lives (`~/.local/share/keyrings/`) and how to back it up.
- [ ] Test that Chrome and Claude store/retrieve credentials after restarting the desktop.

*To fill in a later session. The Office part (identity bridge, vault fix) goes in [09](09-soda-office.md).*
