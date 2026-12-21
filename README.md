<div align="center">

# 🥂 Toast

**Lock your PC. Raise both screens.**

Your Windows lock screen on two monitors instead of one.

![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1-5391FE)
![License](https://img.shields.io/badge/License-GPL--2.0-green)

</div>

## Why

Windows shows the lock screen on your main display and leaves the other one black. Toast mirrors your displays just before locking, then extends them again when you sign in and puts your windows back.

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
| `Test.bat` | Runs `Toast.ps1 test`: mirrors for about 10 seconds, then switches back. Does not lock |
| `Uninstall.bat` | Runs `Toast.ps1 uninstall` |
| `Toast.ps1` | All the logic |

## How it works

1. `Ctrl` + `Alt` + `L` saves your window positions, mirrors the displays, then locks the PC.
2. When you sign in, a scheduled task extends the displays and moves your windows back.

## What it changes on your PC

- Creates two scheduled tasks, `Toast - Lock` and `Toast - Unlock`. They run as you, without admin rights. Unlock also runs at sign-in.
- Removes older Wintermelon tasks.
- Adds a `Lock all screens` desktop shortcut with the hotkey.
- Creates `%LOCALAPPDATA%\Toast`, holding a copy of the script, `wm.dll` (compiled on your PC from the code in the script) and the log.
- Saves open window titles and positions to `windows.json` in that folder while locked. It is deleted after they are restored.

## Is it safe?

Some things here can look suspicious, so this is why they exist:

| You will see | Reason |
| --- | --- |
| Admin prompt | Used during install and uninstall to manage the scheduled tasks |
| `-ExecutionPolicy Bypass` | Lets this script run when Windows blocks scripts by default |
| Hidden window, `conhost --headless` | Stops a console popping up when you lock or sign in |
| C# code inside the script | Calls Windows functions to switch displays and move windows |

The script contains no network code, does not read your password or keystrokes, and collects nothing beyond the window details above. Antivirus tools may still flag scripts that behave this way. Read `Toast.ps1` before running it: it is plain text.

## Uninstall

Run `Uninstall.bat`. It removes the tasks and shortcut. Delete `%LOCALAPPDATA%\Toast` to remove the rest.

## Limitations

- `Win` + `L` and automatic locking do not mirror.
- Screens blink briefly while switching.

## Troubleshooting

The log is at `%LOCALAPPDATA%\Toast\toast.log`.

## Credits

Inspired by [Wintermelon](https://github.com/arun-goud/Wintermelon) by Arun Goud.

## License

[GPL-2.0](LICENSE)
