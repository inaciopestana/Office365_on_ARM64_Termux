# 10 — Install Word, Excel and PowerPoint: Office 365 (ARM64 hybrid, version 2108)

*2108* is the number of the version, build 16.0.14326.20348, one of the first with official ARM64 code: [what it is and why this one](11-office-internals.md#version-2108-what-the-number-is-and-why-this-one).

## Before you start

- The desktop from the previous guides works: Ubuntu 26.04 in the chroot, XFCE, GPU, Chrome ([03](03-chroot-ubuntu-2604.md)–[08](08-keyring.md)).
- **A Microsoft 365 subscription of your own, on a personal account** (outlook.com, hotmail.com…). Nothing here activates Office without
  one. Work or school accounts were not tested.
- About **10 GB free** in `/data`; the download is about 3 GB.
- **Bottles does not need to be installed.** The parts of it that are used here come in this repository ([credits](#credits)).

## Install

### 1. In Termux: dependencies

```sh
cd Office365_on_ARM64_Termux && git pull
SKIP_X11=1 sh scripts/termux/install.sh
su -c "sh $HOME/ubuntu-chroot.sh office"                             # Office in Brazilian Portuguese (default)
su -c "OFFICE_LANG=en-US sh $HOME/ubuntu-chroot.sh office"           # or in another language
```

### 2. In the desktop: Office

```sh
start
```

A terminal titled *Office 365* opens by itself and runs `office365 install`. Microsoft's own
installer runs without a window, so you have to accept [its terms](https://www.microsoft.com/useterms) before: the installation command asks at the beginning, in Termux; if you
did not answer there, or are doing it by hand, this terminal asks (`y` = yes). The Office stage took about 10 minutes on the author's tablet; a slower
connection takes longer. It does this:

| Stage | What happens |
|---|---|
| Soda | downloads the modified runner (~230 MB, SHA-256 checked) |
| Office Deployment Tool | downloads Microsoft's installer from Office's own server (or from microsoft.com) |
| Windows prefix | creates `~/.wine-office365` |
| Office 16.0.14326.20348 | Word, Excel and PowerPoint only, updates off, with the percentage on screen |
| Adjustments | scale, language, OneDrive folders, symbols, menus, crash guard ([11](11-office-internals.md)) |
| First opening | Word opens by itself and closes in less than 1 minute, so that *Sign in* works the first time you use it ([why](11-office-internals.md#the-first-opening)). Do not use it yet |
| Menu and files | *Office 365* menu with Word, Excel and PowerPoint; they become the default apps for `.doc`, `.docx`, `.xls`, `.xlsx`, `.ppt` and `.pptx`, and appear in *Open with* for `.rtf`, `.csv`, templates and macro files. These files get, in Thunar, on the desktop and in every other program, the icons that Windows shows ([11](11-office-internals.md#icons-of-the-files)) |
| Account | **Chrome opens for you to sign in to Microsoft.** At the end, allow it to open the `xdg-open` link |

If something fails or you close the terminal, open the desktop again (the terminal comes back until the installation ends) or run
`office365 install`: finished stages are skipped.

### 3. First time in Word

Open **Applications menu → Office 365 → Word**, click **Sign in** and use the **same account**. Office also asks which data you agree to
send to Microsoft; answer as you prefer. Office then loads the licence and
OneDrive. If the account shows a triangle, close Word and open it again.

To have the same OneDrive as a folder in Thunar, see [13](13-onedrive.md): a double click on a document there opens it in Office straight from the cloud.

### 4. Fonts (automatic)

Office lists hundreds of fonts with a small cloud and downloads each one only when you use it. After you close the first app, the launcher
downloads **all of them at once** in the background (about 1.5 GB), including the Windows 10 ones, from the same Microsoft server and into the same
folder that Office uses. They appear the next time you open Word. It happens once; if it fails, it tries again the next time an app closes.

- Office itself brings the list of fonts. If nothing was downloaded, open Word's font list, choose a font that has the cloud and close Word.
- `--fonts windows` on `office365 install` or `adjust` limits it to the Windows 10 fonts, and `--fonts none` turns it off. It stops if there
  are less than 2 GB free. The log is `~/.cache/office365/fonts.log`.

## Daily use

| Command | What it does |
|---|---|
| menu *Office 365*, or `office365 word` / `excel` / `powerpoint [files]` | opens the app |
| menu *Office 365 → Office settings*, or `office365 settings` | the options below, in [one window](#office-settings) |
| `office365 status` | what is installed, and how many crashes were recorded or avoided |
| `office365 account` | checks the account and signs in again if needed |
| `office365 adjust` | redoes the adjustments without reinstalling |
| `office365 stop` | ends Office, Wine and the sign-in bridge |
| `office365 ready off` / `on` / `status` | Wine and the service of Office wait for the next app, so that it opens sooner: on by default. They take about 360 MB of memory ([11](11-office-internals.md#wine-waiting-for-the-next-app)) |
| `office365 clean` | deletes what was only needed to install, offers to delete a Soda that was replaced, and shows the space that each part uses. The installation already does it at the end |
| `office365 soda previous` / `newest` | goes back to the older Soda that was kept, or to the newest one ([09](09-soda.md#going-back)) |
| `office365 double-click off` / `on` | doc, xls and ppt files open in Office with a double click: on by default. Off, they go back to the program that opened them before |
| `office365 scale 100` … `200` | size of letters and buttons in Office: 100, 125, 150 (default), 175 or 200 |
| `office365 smooth-letters off` / `on` | menus and boxes with smooth letters: on by default ([09](09-soda.md#smooth-letters-and-shapes)) |
| `office365 cloud-fonts all` / `windows` / `none` | which [cloud fonts](#4-fonts-automatic) are downloaded by themselves: all by default |
| `office365 controllers on` / `off` | Wine looks for game controllers: off by default, Office has no use for them |
| `office365 file-window wine` / `ubuntu` | *Open* and *Save As* in the window of Wine, or again in the one of Ubuntu, the default ([11](11-office-internals.md#the-window-that-opens-and-saves-files)) |
| `office365 fonts status`, `windows` or `all` | how many cloud fonts are missing; downloads them now, without waiting for an app to close |
| `office365 composition new` / `2108` | meant to switch `windows.ui`; it makes no difference today ([09](09-soda.md#two-copies-of-windowsuidll)) |
| `office365 log on` / `off` | Office's own detailed log, for diagnosis (it holds personal data: do not publish it) |

### Office settings

![The window Office settings, with a box for each option](img/office-settings.png)

*Office 365 → Office settings* in the applications menu (*Configurações do Office*, if Office is in Portuguese). Each change is applied at once. Those that need Office closed stay grey while
Word, Excel or PowerPoint is open. The version of Soda only appears if an older one was kept. An update does not change what you chose.

To update later: [12](12-stage-by-stage.md#only-soda-and-the-scripts-of-office). Office is not installed again.

Options of `office365 install`: `--language en-US`, `--dpi 96|120|144|168|192` (100% to 200%; the default is 150%),
`--odt FILE` (a Deployment Tool you already downloaded), `--runner FOLDER|ZIP`, `--prefix FOLDER`, `--apps word,excel,powerpoint` (also `outlook`, `onenote`, `access`, `publisher`, **never tested here**), `--no-account`, `--no-menu`,
`--no-defaults`, `--fonts all|windows|none`, `--accept-terms` (you have read and accept the terms; skips the question).

## Present on an external display

You need the [Termux:X11 with a second monitor](02b-termux-x11-no-pinch.md#second-monitor) (the one that the installation command installs) and Soda `soda-office365-r7` or newer.

1. Connect the display, before or after you open the desktop. A window of Termux:X11 opens there with the rest of the desktop; with wireless DeX it can take some seconds.
2. In PowerPoint, tab *Slide Show*, choose **Automatic** in the list *Monitor*, and leave *Use Presenter View* on. PowerPoint remembers it.
3. Press **F5**. The slides fill the external display; the tablet shows the current slide, the next one and your notes.

If the slides open on the tablet, *Monitor* is set to the main monitor.

Things on the external display have the size of 100%, while the tablet keeps its 150%, and there is a panel there too, which the slides cover ([02b](02b-termux-x11-no-pinch.md#the-size-of-things-there)).

## Good to know

- **Do not update Office.** Updates are turned off on purpose: this version is the one that works here. An older Office also stops
  receiving security fixes, so be careful with documents from strangers.
- **Save something unimportant first** and check it on onedrive.com before trusting it with real work.
- **Open and Save As:** *Browse* opens the file window of Ubuntu, with the bookmarks of Thunar. A document chosen or saved in the [OneDrive folder](13-onedrive.md) goes straight to the cloud,
  with AutoSave and versions.
- **Light or dark:** with *File → Account → Office Theme → Use system setting*, Office follows the theme of the desktop: black if it is dark, white if it is light. It looks
  at the theme each time you open an app. With the black theme the page of Word is dark too; *View → Dark Mode → Switch Modes* makes only the page white. Any other theme that you choose there stays, whatever the desktop is.
- The first opening after a reboot is slower if you click in the first seconds of the desktop: the program's files are being read and Wine is starting ([why](11-office-internals.md#wine-waiting-for-the-next-app)).
- If an app crashes while opening, the launcher records it and opens it again by itself (up to 3 times).
- Fonts: the ones downloaded by `office365 fonts` are for use inside Office. Do not copy Windows' own font files here unless your licence allows it.

## Remove it

Everything lives in these places; delete them with the desktop's file manager or `rm`, after `office365 stop`:

```text
~/.wine-office365                      Office and its Windows prefix (documents saved in "Documents" may be inside!)
~/.local/share/office365               launcher, bridge and runner
~/.config/office365, ~/.cache/office365
~/.local/bin/office365, ~/.local/bin/office365-signin-callback
~/.local/share/applications/office365-*.desktop, ~/.config/menus/applications-merged/office365.menu
~/.local/share/desktop-directories/office365.directory, ~/.local/share/icons/hicolor/*/apps/office365-*
~/.local/share/mime/packages/office365-icons.xml (then: update-mime-database ~/.local/share/mime), ~/.local/share/icons/*/*/mimetypes/office365-file-*
~/.config/autostart/office365-setup.desktop (only if the installation did not finish)
```

`~/.config/mimeapps.list.before-office365` is the copy of the file associations from before the installation. The sign-in stays in the keyring
([08](08-keyring.md)) until you delete it there.

## Credits

- **[Bottles](https://usebottles.com)** (mirkobrombin and contributors, GPL-3.0): the Soda runner, the *identity bridge* that signs in to
  the Microsoft account, and the recipe of Windows components that the Office installer needs. This project uses that basic structure;
  the bridge is redistributed in [`office/bridge/`](../office/bridge/README.md) with its licence and our changes marked. If you
  use Bottles, the same runner also works inside it.
- [Wine](https://www.winehq.org) and [Valve's Proton/Wine](https://github.com/ValveSoftware/wine); [FEX-Emu](https://github.com/FEX-Emu/FEX).
- [ttv20/wine4office](https://github.com/ttv20/wine4office): the idea of handing the personal-account ticket to the licence request.
- Microsoft, Word, Excel, PowerPoint, OneDrive and Microsoft 365 are trademarks of Microsoft. This project is not affiliated with it and
  redistributes none of its files.
