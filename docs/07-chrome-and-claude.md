# 07 — Chrome and Claude in the chroot

> **Status: partly open.** Only what was confirmed is here. Still to record: **how Chrome and Claude were
> installed** (package/repository/version); that information was not available when this document was written.

## Chrome — the one command that works well

```sh
/usr/bin/google-chrome-stable --no-sandbox --test-type %U
```

- `--no-sandbox`: the chroot does not offer Chrome's sandbox (no usable *user namespaces*/suid here).
- `--test-type`: removes the `--no-sandbox` warning bar from the browser.
- **Open Chrome only this way.** Opening it through any other route (XFCE's default browser → `exo-open`, `xdg-open`, `Gio`)
  uses a different environment and **breaks the keys stored in the keyring** (see [08](08-keyring.md)).
- For scripts and programs that need to open a URL outside the desktop terminal, use the utility
  [`scripts/chroot/chrome-certo`](../scripts/chroot/chrome-certo): it copies the environment of the XFCE panel/session
  (`DISPLAY`, `DBUS_SESSION_BUS_ADDRESS`…) and opens Chrome with the exact command above.
  ```sh
  install -D -m 755 scripts/chroot/chrome-certo ~/.local/bin/chrome-certo
  chrome-certo https://example.com
  ```
  It only accepts addresses and file paths (nothing starting with `-` becomes a Chrome option).

### Messages in the Termux terminal

Chrome and Electron dumped `glXGetMscRateOML` and `XFree86-VidModeExtension` repeatedly into the Termux terminal
(and the author suspected battery drain). `start-desktop` now redirects the desktop output to
`~/.desktop.log`, filtering those two messages ([04](04-desktop-xfce-termux-x11.md)). If something does not open, check that log.

### Open (Chrome)

- [ ] How Chrome was installed in the chroot (arm64): source, version, commands.
- [ ] Whether there is a custom `.desktop` launcher in the menu with the command above (`%U`).

## Claude in the chroot

- [ ] Open: **what was installed** (Electron app/AppImage/.deb, or Claude Code in the terminal), version and
  required run parameters (for example `--no-sandbox`, GPU variables).
- What is known: when using Chrome **or Claude** (Electron) in the chroot, the EGL/Xlib messages above appeared — the same filter covers both.

*To fill in a later session: install commands, launchers, and login tests.*
