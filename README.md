<div align="center">

# 🥂 Toast

Mirrors your second monitor onto the lock screen instead of leaving it black.

![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE)
![License](https://img.shields.io/badge/License-GPL--2.0-green)

</div>

## Why

Windows locks only your main display and leaves the rest black. Toast mirrors your displays before locking, then extends them again and restores your windows on sign-in.

![Toast demo](toast-preview.jpeg)

## Features

- One hotkey: `Ctrl` + `Alt` + `L`
- Window positions restored after sign-in
- No console popups
- Nothing to build

## Quick start

1. Download and unzip.
2. Run `Test.bat`.
3. Run `Install.bat` and accept the prompt.
4. Press `Ctrl` + `Alt` + `L`.

## What each file does

| File | What it does |
| --- | --- |
| `Install.bat` | Runs `Toast.ps1 install` |
| `Test.bat` | Runs `Toast.ps1 test`: mirrors ~10s, switches back. Doesn't lock |
| `Uninstall.bat` | Runs `Toast.ps1 uninstall` |
| `Toast.ps1` | All the logic |

## How it works

1. `Ctrl` + `Alt` + `L` saves window positions, mirrors displays, locks.
2. On sign-in, a scheduled task extends displays and moves windows back.

## What it changes on your PC

- Creates two scheduled tasks, `Toast - Lock` and `Toast - Unlock`, running as you (no admin). Unlock also runs at sign-in.
- Removes older Wintermelon tasks.
- Adds a `Lock all screens` desktop shortcut bound to the hotkey.
- Creates `%LOCALAPPDATA%\Toast`: a copy of the script, `wm.dll` (compiled locally from the script), and the log.
- Saves window titles/positions to `windows.json` there while locked — deleted after restore.

## Is it safe?

| You'll see | Why |
| --- | --- |
| Admin prompt | Needed to manage scheduled tasks during install/uninstall |
| `-ExecutionPolicy Bypass` | Lets the script run under default Windows policy |
| Hidden window / `conhost --headless` | No console popup on lock or sign-in |
| C# inside the script | Calls Windows APIs to switch displays and move windows |

No network code, no password/keystroke capture, no data beyond the window details above. Read `Toast.ps1` yourself — it's plain text.

## Uninstall

Run `Uninstall.bat`, then delete `%LOCALAPPDATA%\Toast`.

## Troubleshooting

Log: `%LOCALAPPDATA%\Toast\toast.log`.

## License

[GPL-2.0](LICENSE)
