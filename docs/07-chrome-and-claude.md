# 07 — Chrome and Claude in the chroot

> **Status: partly open.** The Chrome command and its keyring rule were confirmed by the author. The **install procedures
> below are written but were not run on the tablet**; how the author originally installed them was not recorded.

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

### Install (apps menu, default: all) — **not yet run on the tablet**

`su -c "sh ~/ubuntu-chroot.sh apps"` ([04](04-desktop-xfce-termux-x11.md)) installs Chrome from Google's official arm64 package:

1. downloads `https://dl.google.com/linux/direct/google-chrome-stable_current_arm64.deb` (~125 MB), checks with `dpkg-deb` that it is
   the `google-chrome-stable` package for `arm64`, and installs it **through apt** so dependencies are resolved (the same
   package is also served from Google's apt repository, which the `.deb` registers);
2. installs `gnome-keyring` and `libsecret-1-0` if missing (see [08](08-keyring.md));
3. writes `~/.local/share/applications/google-chrome.desktop` (it overrides the system one) with **the author's validated command plus
   one addition: `--lang=<code>`**:
   `/usr/bin/google-chrome-stable --no-sandbox --test-type --lang=pt-BR %U` — the new-window and incognito entries get the same flags;
4. saves the code in `~/.config/tab-chroot/chrome-lang`, and `chrome-certo` adds the same `--lang=` when it opens Chrome.

**Interface language: default `pt-BR`.** Choose another in the menu, with `CHROME_LANG=en-US` (any code such as `es`, `fr`, `de`, `it`,
`ru`, `ja`, `zh-CN`, `pt-PT`), or later with `su -c "sh ~/ubuntu-chroot.sh chrome-idioma"`.
> `--lang` is Chrome's documented switch for the UI language on Linux, but **its effect on this setup was not tested**; it is the
> only change to the command the author validated. If you prefer to keep the command byte-for-byte, edit the `Exec=` lines.

### Open (Chrome)

- [ ] Confirm on the tablet: Chrome starts from the dock/menu with the generated launcher and shows the chosen language.
- [ ] How Chrome had been installed originally (the apps menu now defines the method; the author's earlier method is not recorded).

## Claude Desktop in the chroot

The apps menu (`claude`) uses Anthropic's **official apt repository** for Claude Desktop on Linux (public beta; Ubuntu/Debian,
amd64 and arm64):

1. fetches the signing key `https://downloads.claude.ai/claude-desktop/key.asc` and **refuses to continue unless its fingerprint is
   `31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE`**;
2. installs it to `/usr/share/keyrings/claude-desktop-archive-keyring.asc` and writes
   `/etc/apt/sources.list.d/claude-desktop.list`:
   `deb [arch=amd64,arm64 signed-by=…] https://downloads.claude.ai/claude-desktop/apt/stable stable main`;
3. `apt-get update && apt-get install claude-desktop`, plus `gnome-keyring`/`libsecret` (the app keeps your sign-in in the keyring);
4. copies the package's `.desktop` file to `~/.local/share/applications/` with **`--no-sandbox` added** to `Exec=` — the same reason
   as for Chrome (no usable sandbox in the chroot). **This flag is an assumption by analogy with Chrome and is untested.** The app
   also refuses to run as root, so use it as the normal chroot user (the desktop already does).

Per Anthropic's documentation, *Cowork* needs KVM/QEMU, which the chroot does not have, and *Computer Use* is not available on Linux.
The EGL/Xlib warnings from Chrome/Electron are filtered by `start-desktop` as described above.

### Open (Claude)

- [ ] Confirm the install, the launcher, the sign-in (keyring) and the exact flags on the tablet; record the installed version.
- [ ] Claude Code in the terminal is a different product and is not covered by this menu.

*Sources:* Google's arm64 Linux Chrome package and apt repository (Chrome for Linux ARM64 announcement coverage: OMG! Ubuntu,
Korben, CNX Software); Anthropic's Claude Desktop for Linux documentation and release notes (beta from 2026-06-30).
