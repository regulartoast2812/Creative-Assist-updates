# Creative Assist

Sage and Edie, your helpers for notes and for editing in Premiere Pro and After Effects.

## Install

**Windows:** open PowerShell (Start, type `PowerShell`) and paste:

```powershell
irm https://raw.githubusercontent.com/regulartoast2812/Creative-Assist-updates/main/install.ps1 | iex
```

**Mac:** open Terminal (Spotlight, type `Terminal`) and paste:

```bash
curl -fsSL https://raw.githubusercontent.com/regulartoast2812/Creative-Assist-updates/main/install.sh | bash
```

It downloads the newest release, checks it, installs it and opens it. Then open it from Start (Windows) or Spotlight
(Mac): **Creative Assist**.

Already using the copy you were sent as a file? Quit it, run the command, and use the new one from now on. Your
settings and work carry over. You can delete the old folder or zip afterwards.

## Updates

- **Helpers:** when a helper has an update, a dot appears on it and in the Updates button at the bottom of the left
  rail. Press **Update** on that helper. Nothing changes until you do, and **Put back the previous version** undoes it.
- **The whole app:** now and then an update needs a new copy of the app. The Updates panel says so: quit Creative Assist
  and run the same install command again.

## What's in this repo

`install.ps1` and `install.sh` are the installers. The app itself is under
[Releases](https://github.com/regulartoast2812/Creative-Assist-updates/releases). `manifest.json` (signed) and
`blobs/` are the helper updates the app downloads by itself.
