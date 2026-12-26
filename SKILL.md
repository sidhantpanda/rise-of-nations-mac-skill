---
name: rise-of-nations-mac
description: Install, check, repair and test Rise of Nations - Extended Edition (Steam) on a Mac through Porting Kit / Wine. Use when the game shows a blank or black screen, plays music with no picture, crashes at launch or at the main menu, reports a DirectX 10/11 or Direct3D error, logs "Insufficient Memory" graphics errors, or will not go fullscreen, and when someone wants to set the game up on a Mac. Also useful for other 32-bit DirectX 10/11 games under Wine on Apple Silicon.
---

# Rise of Nations: Extended Edition on Mac

`scripts/ron.sh` does the checking, fixing, testing and undoing. Paths below are relative to this skill's folder. Run the script with `bash`; it needs nothing beyond macOS itself.

| Command | What it does | Changes anything? |
|---|---|---|
| `bash scripts/ron.sh check` | Checks the Mac, Porting Kit, game files and graphics setup | No |
| `bash scripts/ron.sh fix` | Backs up, then applies the whole fix | Yes |
| `bash scripts/ron.sh test` | Opens the game for 30 seconds and counts graphics errors | No |
| `bash scripts/ron.sh patch-dll FILE` | Sets `NX_COMPAT` on one extra DLL | Yes, with backup |
| `bash scripts/ron.sh fullscreen on` (or `off`) | Changes fullscreen and matches the game to the screen size | Yes, with backup |
| `bash scripts/ron.sh undo` | Reverts the latest change made by the script | Yes |

If the app is not found, or there are several, add `--app "/path/to/the game.app"`.

## Rules

- Run `check` first and fix only what it reports.
- Before `fix`, `patch-dll` or `undo`, ask the user to save, then quit the game and the Steam inside the game app. The script refuses to run while either is open.
- Before `test`, tell the user that the game will open on their screen for about 30 seconds and that they should not click.
- Never download DLLs from "DLL download" sites. Missing files come from Steam, Porting Kit or Microsoft installers only.
- A clean `test` means there are no graphics errors. It does not prove that the picture is visible, whole and correctly sized. Ask the user what they see.
- The user needs their own Steam copy of the game. Do not copy game files or a finished app between people: the app contains a Steam login.

## Step 1: Prepare the Mac

1. **Rosetta 2** (Apple Silicon only). The Wine engine is an Intel program.
   ```
   softwareupdate --install-rosetta --agree-to-license
   ```
   Test it with `arch -x86_64 /usr/bin/true && echo OK`. Running the install again is harmless. Intel Macs do not need Rosetta.
2. **Porting Kit** must be in Applications. Download it only from https://www.portingkit.com.
3. **Disk space:** about 10 GB free. The finished app is about 6.5 GB.

## Step 2: Install the game

1. In Porting Kit, find **Rise of Nations: Extended Edition** and install it. The Windows parts (fonts, Visual C++ runtimes, DirectX files) install automatically. Let it finish.
2. Porting Kit creates an app, normally in `~/Applications`. Open it. A **Windows** version of Steam starts inside it.
3. Sign in and install the game **in that Steam**. The Mac version of Steam cannot install it.
4. Quit that Steam completely when the download is done.

## Step 3: Check

Run `check`. It verifies:

- **Mac:** Rosetta, disk space, Porting Kit.
- **Game:** `riseofnations.exe`, `patriots.exe` (the launcher), `d3dgl.dll`, `d3dcompiler_46.dll`, `d3dcompiler_47.dll`, `steam_api.dll`, `dssl.dll`, `wmstubber.dll`, the multiplayer and video DLLs, and the data folders. It also checks that Steam's own record says "fully installed" (`StateFlags` 4).
- **Windows runtimes** in `drive_c/windows/syswow64`: Visual C++ 2010-2022, `ucrtbase`, `msxml3`, `d3dcompiler_47`, `d3dx9_43`, `dsound` and the DirectMusic files.
- **Graphics fix:** D3DMetal off, DXMT installed, `NX_COMPAT` set on the audio DLLs, no leftover graphics DLLs in the game folder.

On a new install, failures under "Graphics fix" are expected. Step 4 repairs them.

**Missing game files:** in the Steam inside the app, right-click the game > Properties > Installed Files > Verify integrity of game files.

**Missing Windows files:** right-click the game app > Show Package Contents > Contents > open `Wineskin.app` > Winetricks, and install what matches:

| Missing | Winetricks item |
|---|---|
| `msvcp100` | `vcrun2010` |
| `msvcp110` | `vcrun2012` |
| `msvcp120` | `vcrun2013` |
| `msvcp140`, `vcruntime140`, `concrt140` | `vcrun2022` |
| `ucrtbase` | `ucrtbase2019` |
| `d3dcompiler_47` | `d3dcompiler_47` |
| `d3dx9_43` | `d3dx9` |
| `msxml3` | `msxml3` |
| `dsound` | `dsound` |
| `dmusic`, `dmime`, `dmloader`, `dmsynth`, `dswave` | `directmusic` |

If many are missing, reinstalling the app from Porting Kit is quicker. Run `fix` again after any Winetricks change, because it can put the old files back.

## Step 4: Fix

With the game and its Steam closed, run `fix`. It is safe to run more than once. It:

1. **Turns off D3DMetal** (`D3DMETAL` and `D3DMETAL_FORCE` in the app's `Info.plist`).
2. **Moves `d3d11.dll`, `d3d10core.dll` and `dxgi.dll` out of the game folder**, if an earlier DXVK attempt left them there.
3. **Installs DXMT 0.81** from its official GitHub release after verifying its checksum. DXMT translates DirectX 10/11 to Apple's Metal. The 32-bit `d3d11`, `d3d10core`, `dxgi` and `winemetal` DLLs go into the Wine engine (`wine/lib/wine/i386-windows`) and `syswow64`; `winemetal.so` goes into `wine/lib/wine/x86_64-unix`. The 64-bit DLLs stay as they are, because Steam's own windows use them.
4. **Sets the `NX_COMPAT` flag on 11 old Microsoft audio DLLs** in `syswow64`: `dsound`, `dmusic`, `dmusic32`, `dmime`, `dmloader`, `dmsynth`, `dswave`, `dmband`, `dmcompos`, `dmscript`, `dmstyle`. This is the step that fixes the blank screen.

Backups go to `~/RiseOfNations-fix-backups`.

## Step 5: Test

1. Open the game app and wait for its Steam window, signed in.
2. Run `test`. A good result is: ran for 30 s, DXMT used, Direct3D started, 0 graphics errors, every DLL has `NX_COMPAT`.
3. Ask the user to click Play in Steam, then Play in the launcher, and confirm that there is a picture in the intro videos and main menu, and that a quick match works with sound.

## Step 6: Fullscreen (optional)

Get windowed mode working first. Then quit the game and run `fullscreen on`. This sets `Fullscreen=1` and also sets `Windowed Width` and `Windowed Height` to the size of the Mac screen, in points (for example 1800 and 1169). All three lines matter: in fullscreen the game switches the display to its saved *window* size, so a small saved size gives a zoomed-in, cropped picture. Run the command again after changing screen, or the scaling in System Settings > Displays. The lines are in `drive_c/users/<name>/AppData/Roaming/Microsoft Games/Rise of Nations/rise2.ini`. Edit it only while the game is closed. If the screen goes blank, press Cmd+Option+Esc, force quit the game (possibly listed as `wine64`) and run `fullscreen off`.

## Symptoms

| Symptom | Likely cause | Action |
|---|---|---|
| Closes about 10 seconds after launch, exit code 3, or a DirectX 10/11 error | D3DMetal is on. It is 64-bit only and this game is 32-bit, so Wine falls back to old OpenGL graphics | `fix` |
| Blank screen but music plays | A loaded DLL lacks `NX_COMPAT`, so the Mac rejects every frame | `fix`, then `test` |
| Log says `kIOGPUCommandBufferCallbackErrorOutOfMemory` / "Insufficient Memory" | Same as above. It is usually **not** a real memory shortage | `fix`, then `test` |
| Crash at the main menu, exit code -1073740791 (`0xC0000409`), log says `SwapDeviceContextState` | DXMT 0.80 or older lacks that function | `fix` installs 0.81 |
| `test` lists other DLLs without `NX_COMPAT` | One such DLL is enough to blank the screen | `patch-dll` on each, then `test` |
| It worked, then broke | Porting Kit, Winetricks or an engine change replaced files | `check`, then `fix` |
| Fullscreen is zoomed in and most of the picture is cut off | The saved window size does not match the screen | Quit the game, `fullscreen on` |
| Game runs but no window in fullscreen | Fullscreen window minimised or failed | `fullscreen off` |
| The app does not reopen just after quitting | The old copy was still shutting down | Wait 10 seconds and open it again |
| Nothing opens at all, or "bad CPU type" | Rosetta is missing | Step 1 |

Steam's launch history, with exit codes, is in `drive_c/Program Files (x86)/Steam/logs/gameprocess_log.txt`.

## Why the blank screen happens

`NX_COMPAT` is a flag in a Windows program file that says it works with non-executable memory. If any loaded DLL lacks it, Wine makes nearly all of the game's memory executable. On recent macOS versions the graphics driver then rejects buffers in that memory and reports "Insufficient Memory". Sound is not affected, so the music plays. The old DirectX audio DLLs that Porting Kit installs predate the flag. This affects DXVK as well as DXMT, so switching between them does not help. DXMT issue 161 (https://github.com/3Shain/dxmt/issues/161) describes the same mechanism.

## What did not work

- **D3DMetal:** cannot run 32-bit games.
- **DXVK 1.10.3 for macOS:** stopped the launch crash, but the screen was blank. It was not retested after the `NX_COMPAT` fix.
- **DXMT 0.80:** blank, then crashed at the main menu.
- **DXMT 0.81 alone:** no crash, but still blank until the audio DLLs were flagged.
- **Flagging `riseofnations.exe`:** it already has the flag.
- **Disabling the Steam overlay:** no difference.

## If it still fails

1. Run `test` and read the log path it prints. Look for lines starting with `err:`.
2. Compare the setup with the tested one below. A different Wine engine is the first suspect.
3. If a newer DXMT is needed, take it from https://github.com/3Shain/dxmt/releases, and update the version, URL and every checksum at the top of `scripts/ron.sh`. Use a build whose DLLs contain the text "Wine builtin DLL".
4. To start clean, run `undo` until it says there is nothing left, or reinstall the app from Porting Kit.

## Tested setup

One Mac: M1 Pro, 16 GB, macOS 27.2.1, Porting Kit 7.0.2, Wineskin 3.0.6_2, engine `WS12WineSikarugir10.0_3`, game build 14787288, DXMT 0.81 (December 2026). Windowed play was confirmed. Fullscreen was measured at the correct size with no graphics errors. Long sessions, external displays, multiplayer and Intel Macs were not confirmed.
