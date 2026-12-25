# 08 — Keyring (gnome-keyring / Secret Service)

The keyring is where Chrome keeps the keys to its saved passwords, where Claude Desktop keeps its sign-in, where ZapFast keeps the key of its messages, and where the Office
sign-in bridge keeps the Microsoft account ([11](11-office-internals.md)). All of them talk to it through D-Bus
(`org.freedesktop.secrets`), so **every program must run inside the same desktop session**.

## How it is set up on the author's tablet (checked on 2026-12-23)

| Item | Value |
|---|---|
| Packages | `gnome-keyring` 50.0, `libsecret-1-0`, `libsecret-tools` 0.21.7, `gcr`, `gcr4` (the prompt windows), `libpam-gnome-keyring`, `dbus-x11` |
| Who starts it | nobody by hand: the first program that asks for a secret makes D-Bus start `/usr/bin/gnome-keyring-daemon --start --foreground --components=secrets` |
| D-Bus session | `start-desktop` ends with `dbus-launch --exit-with-session startxfce4`; `DBUS_SESSION_BUS_ADDRESS` points to `/tmp/dbus-…` |
| Vault | `~/.local/share/keyrings/Default_keyring.keyring`, **without a password** (a text file that begins with `[keyring]`), named as the default in `~/.local/share/keyrings/default` |

`ubuntu-chroot.sh apps` (Chrome, Claude) installs `gnome-keyring` and `libsecret-1-0`; `ubuntu-chroot.sh office` adds `gcr`, `gcr4` and `libsecret-tools` (the
`secret-tool` command); `dbus-x11` comes with the desktop. The PAM files installed by
`libpam-gnome-keyring` do not matter here: the desktop is started without a login screen, so nothing unlocks a vault for you.

## With or without a password?

The first time a program stores something, a window asks for the password of the new vault.

- **Leave it blank** (what the author uses): never asks again. The secrets are readable by anyone who can read your files; on this
  setup that already means anyone with root on the tablet.
- **Set a password**: the vault is encrypted and asks once per desktop session. Office works too, but its launcher waits for you to type it.

Back it up by copying `~/.local/share/keyrings/` **with the desktop closed**. Never publish it: it holds sign-in tokens.

## Rules that save you trouble

- **Open Chrome only with the command in [07](07-chrome-and-claude.md).** Another route runs it in a different environment and it loses the keys to
  what it had stored. Links clicked in other programs are sent through `chrome-launch`, which uses that command.
- **A vault without a password cannot read back values that contain a backslash.** The entry is written, but comes back empty (0 bytes) as
  soon as the file is read again. Reproduced off the tablet with gnome-keyring 46.1: the text vault loses it, an encrypted vault
  does not. JSON with `\uXXXX` escapes (an accented name is enough) is the usual victim; writing it with `ensure_ascii=False` avoids the
  problem. This is what made the Microsoft account disappear from Office at random; the bridge in this repository already
  writes without backslashes and checks what it wrote.
- Do not kill `gnome-keyring-daemon` while programs are open.
- Harmless in the start logs: `No GPG agent found`, `No SSH authentication agent found`.

## Check it

```sh
# inside the desktop's terminal
secret-tool store --label=test app test <<< hello && secret-tool lookup app test && secret-tool clear app test
```

`hello` must come back. `Cannot autolaunch D-Bus without X11` or no answer means that the terminal is not inside the desktop session.
