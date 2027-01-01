# 13 — OneDrive as a folder, on demand

`~/OneDrive` appears in Thunar's bookmarks and shows every file of your OneDrive. **Nothing is downloaded until you open it**: looking at a folder only
brings names, sizes and dates. It is made with [rclone](https://rclone.org) (MIT) and the program [`onedrive-folder`](../scripts/chroot/onedrive-folder).

## Turn it on

The [installation command](../README.md#installation) installs it, unless you answer *no* to item 7 of its questions. (By hand: item `onedrive` of the
[apps menu](04-desktop-xfce-termux-x11.md#optional-apps-ubuntu-chrootsh-apps).) It does nothing until you sign in:

1. Click **OneDrive** in Thunar's side pane and double-click **Open OneDrive**, the only thing in the folder. Or: **Applications → Internet → OneDrive**.
2. Chrome opens Microsoft's page: choose the account and allow *rclone* to use the files.
3. The folder opens with your files, and from then on it comes back by itself with the desktop.

The permission is kept in `~/.config/onedrive-folder/rclone.conf`, readable only by your user (and by root).

## What happens to a file

| When | What it does |
|---|---|
| you look at a folder | the list is already here (see below); nothing is downloaded. Thumbnails are turned off for this folder, because they would download every picture |
| you open a file | it is downloaded and **the copy stays on the disk**: the next time it opens at once |
| you change it and close it | it is sent to the cloud about 5 s later. Without internet, or if you log out before, it is sent the next time |
| it changes in the cloud | within about 30 s the open window shows it, and **the copy on the disk is updated** |
| it is deleted in the cloud | it leaves the folder; its copy leaves the disk the next time the desktop opens |
| you delete it in the folder | **it is deleted in OneDrive too**, and goes to OneDrive's recycle bin (onedrive.com). Thunar warns that it cannot use the local trash |
| it changed in both places | what you saved here wins; the other version is in the history of the file, on onedrive.com |
| the disk is nearly full (less than 4 GB free) | the copies used longest ago are dropped |

A program that needs to look inside a file to know its type (files without an extension) reads the beginning of it, at most about 1 MB; those pieces are
deleted the next time the desktop opens.

## The lists of the folders

rclone keeps the lists (names, sizes, dates) in memory, so they are loaded again each time the desktop opens: all of them at once, in the background, as soon as the
folder is there. After that a click on a folder does not ask the cloud anything. Microsoft sends about 1,000 names in each answer, so this takes a few seconds, more with many thousands of files; `onedrive-folder
status` says how long the last time took. Until then, the folders most likely to be opened are read first: the ones of the files you used last, and the ones near the top. Every 30 s one small question goes to Microsoft, "what changed since the last time?" (the
[delta](https://learn.microsoft.com/graph/api/driveitem-delta) of Microsoft Graph), and only the folders in the answer are read again. A list that is here is never thrown away before the new one arrives, not even without internet. Folders of other
people that you added to your OneDrive are the exception: their changes are not announced, so their lists are good for 5 minutes. The names are kept in
`~/.cache/onedrive-folder/names.db`.

**Do not delete files in `~/OneDrive` to save space**: it is the cloud, not a copy. For that there is `onedrive-folder free`. To stop using it: `onedrive-folder remove`.

## Word, Excel and PowerPoint

With a double click, Office opens the file **straight from the cloud** (`https://d.docs.live.net/…`), as in Windows: AutoSave, versions and shared links
keep working, and rclone does not download it. For this, Office must be signed in to the same account. Opened through the folder, like in any other program, Word
saves by creating a new file and deleting the old one: the text is the same, but in OneDrive it is another file, without the history and the links.

The same in *Open* and *Save As* inside Office: [that window](11-office-internals.md#the-window-that-opens-and-saves-files) shows the OneDrive folder in its bookmarks, and a document chosen or
saved there goes straight to the cloud.

`onedrive-folder office local` opens them through the folder; `office cloud` goes back. PDFs, pictures and everything else always go through the folder.

## Commands

| Command | What it does |
|---|---|
| `onedrive-folder` | opens the folder (signs in the first time) |
| `status` | is it on, how much is on the disk, how many names are in the lists, what is still to be sent, last messages |
| `free` | deletes the copies on the disk; the files stay in the cloud |
| `start`, `stop` | shows or hides the folder |
| `setup` | signs in again, for example with another account |
| `remove` | turns it off, forgets the sign-in and takes the bookmark away; nothing is deleted in the cloud. The menu entry stays, to turn it on again |

## How it works here

- Why not Microsoft's own client under Wine: its files on demand need Windows' Cloud Files API (`cldapi`), and Wine only has empty functions in its place.
- Samsung's DEFEX kills setuid programs, and `fusermount3` is one. rclone runs as your user and finds `onedrive-folder` under that name; it asks for the mount
  through the `sudo` of the chroot ([03](03-chroot-ubuntu-2604.md#sudo-does-not-work-samsung-defex--the-bridge)) and hands `/dev/fuse` over to rclone. On an ordinary Linux the real `fusermount3` is used.
- `~/OneDrive` is a link to `~/.local/share/onedrive-folder/OneDrive`: Thunar does not list a drive that is inside a hidden folder, so it appears only once, in
  the bookmarks. `x-gvfs-notrash` in `/run/mount/utab` keeps Thunar from creating a `.Trash` folder in the cloud.
- rclone's own configuration fails for some personal accounts, so the script asks Microsoft for the drive itself. Files of the Personal Vault and *Shared with me* do
  not appear (a limit of rclone).
- rclone can ask for the changes by itself, but it finds the folder by a path that Microsoft's documentation says is not in the answer. So `onedrive-folder` asks,
  finds the folder by its id, and tells rclone (`vfs/refresh`, over a socket that only your user can open). It then "touches" the permissions of what changed,
  which rclone ignores, so that the kernel announces it to Thunar.
- When the cloud is not mounted (not signed in, stopped, no root), the folder underneath only has the file *Open OneDrive* and cannot be written to: a file saved there by
  mistake would stay on the tablet, hidden, instead of going to OneDrive.
- Everything it keeps is in `~/.cache/onedrive-folder` (copies, `names.db`, `rclone.log`).

## If something goes wrong

| Symptom | What to do |
|---|---|
| The folder only has *Open OneDrive* | double-click it. `onedrive-folder status` says why it was off |
| *The sign-in expired* | open **OneDrive** in the menu and sign in again; the copies on the disk stay. Microsoft may ask for this after a few months without use or a change of password |
| *OneDrive did not open yet; it keeps trying* | the last messages come below it. Without internet it opens by itself when the network is back |
| `~/OneDrive already exists and is not empty` | you had a folder with that name: rename it and run `onedrive-folder setup` |
| A bookmark that you deleted | it does not come back by itself: drag `~/OneDrive` to the side pane |
