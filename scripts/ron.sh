#!/bin/bash
# Rise of Nations: Extended Edition on Mac (Porting Kit) - check, fix, test, undo.
# Uses only tools included with macOS. Run "ron.sh help" for usage.
set -u
DXMT_VER=v0.81
DXMT_URL="https://github.com/3Shain/dxmt/releases/download/v0.81/dxmt-v0.81.tar.gz"
DXMT_SHA=476e59eccd974c3dc74510ea8a9d8d923684414ff1a67c3c76d919cc05eccbe3
DXMT_DLLS="d3d11 d3d10core dxgi winemetal"
AUDIO_DLLS="dsound dmusic dmusic32 dmime dmloader dmsynth dswave dmband dmcompos dmscript dmstyle"
APPID=287450
PROCS='[Ss]team\.exe|steamwebhelper\.exe|patriots\.exe|riseofnations\.exe|bin/wineserver'
GAMEPROCS='patriots\.exe|riseofnations\.exe'
BROOT="$HOME/RiseOfNations-fix-backups"
APP=""; FAILS=0; WARNS=0; BK=""; TMPD=""

usage(){ cat <<'E'
Usage: bash ron.sh COMMAND [--app "/path/to/Rise of Nations.app"]
  check               Read-only. Checks the Mac, Porting Kit, game files and graphics setup.
  fix                 Backs up, then applies the graphics fix. Quit the game and Steam first.
  test                Opens the game for about 30 s and counts graphics errors.
                      The Windows Steam inside the game app must be open and signed in.
  patch-dll FILE      Sets NX_COMPAT on one extra 32-bit DLL inside the app (with backup).
  fullscreen on|off   Changes fullscreen, matching the game to the screen size. Quit the game first.
  undo                Reverts the most recent change made by this script.
E
}
pass(){ echo "PASS  $*"; }
fail(){ echo "FAIL  $*"; FAILS=$((FAILS+1)); }
warn(){ echo "WARN  $*"; WARNS=$((WARNS+1)); }
die(){ echo "STOP  $*" >&2; exit 1; }
cleanup(){ [ -n "$TMPD" ] && rm -rf "$TMPD"; }
trap cleanup EXIT

# Prints "<nx|nonx|pe64|notpe> <builtin|native>" for a file.
peinfo(){ /usr/bin/perl -e '
  open(F,"<",$ARGV[0]) or do{print "notpe native\n";exit}; binmode F; read(F,$d,65536);
  $b = index(substr($d,0,256),"Wine builtin DLL")>=0 ? "builtin":"native";
  $p = length($d)>64 ? unpack("V",substr($d,60,4)) : 0;
  if(!$p || $p+96>length($d) || substr($d,$p,4) ne "PE\0\0"){print "notpe $b\n";exit}
  if(unpack("v",substr($d,$p+24,2))!=0x10b){print "pe64 $b\n";exit}
  print((unpack("v",substr($d,$p+94,2))&0x100)?"nx $b\n":"nonx $b\n")' "$1"; }

setnx(){ /usr/bin/perl -e '
  open(F,"+<",$ARGV[0]) or die "open: $!"; binmode F; read(F,$d,65536);
  $p=unpack("V",substr($d,60,4)); die "not PE" unless substr($d,$p,4) eq "PE\0\0";
  die "not 32-bit" unless unpack("v",substr($d,$p+24,2))==0x10b;
  $v=unpack("v",substr($d,$p+94,2)); seek(F,$p+94,0); print F pack("v",$v|0x100); close F or die' "$1"; }

find_app(){
  if [ -z "$APP" ]; then
    local n=0 a list=""
    while IFS= read -r a; do
      [ -f "$a/Contents/SharedSupport/prefix/drive_c/Program Files (x86)/Steam/steamapps/common/Rise of Nations/riseofnations.exe" ] || \
        case "$(basename "$a" | tr '[:upper:]' '[:lower:]')" in *"rise of nations"*) ;; *) continue;; esac
      [ -d "$a/Contents/SharedSupport/prefix" ] || continue
      n=$((n+1)); APP="$a"; list="$list
  $a"
    done < <(find "$HOME/Applications" /Applications -maxdepth 3 -name '*.app' -prune 2>/dev/null)
    [ $n -gt 1 ] && { APP=""; die "More than one Rise of Nations app found. Choose one with --app:$list"; }
    [ $n -eq 0 ] && return 1
  fi
  C="${APP%/}/Contents"; S="$C/SharedSupport"; P="$S/prefix"; W="$S/wine/lib/wine"; SW="$P/drive_c/windows/syswow64"
  ST="$P/drive_c/Program Files (x86)/Steam"; G="$ST/steamapps/common/Rise of Nations"; PL="$C/Info.plist"
  [ -d "$P" ] || die "Not a Porting Kit app: $APP"
}
ini(){ find "$P/drive_c/users" -path '*Microsoft Games/Rise of Nations/rise2.ini' -type f 2>/dev/null | head -1; }
inival(){ sed -n "s/^$2=\([0-9]*\).*/\1/p" "$1" | head -1; }
# Main screen size in points, as "W H".
screen(){ /usr/bin/osascript -l JavaScript -e 'ObjC.import("AppKit"); var f=$.NSScreen.screens.objectAtIndex(0).frame.size; Math.round(f.width)+" "+Math.round(f.height)' 2>/dev/null; }
plget(){ /usr/bin/plutil -extract "$1" raw -o - "$PL" 2>/dev/null; }
sha(){ shasum -a 256 "$1" 2>/dev/null | cut -d' ' -f1; }
dxmt_sha(){ case "$1" in
  d3d10core) echo 766898c9b753f1a6954acbb0214b1148f22ec17e4c677864ed1e6067938d39b0;;
  d3d11) echo fe3e53aa41229a83e3d7bbc731d1daf66567f54d9aaa0d010e42f140ece2df39;;
  dxgi) echo d684a8a3f5f42e97a02fa20edf683b2d89cce6a51178cd9b78e127373d1238f6;;
  winemetal) echo de86739f50bf29788bdfc276810369caf3bfe16d0453985d2191500c3e3ebc4a;;
  so) echo e45f6c936ac61e241c40b86a49f1ac59706de68bb392b32d5be5b8e1ed585ca0;; esac; }

rosetta_ok(){ [ "$(sysctl -n hw.optional.arm64 2>/dev/null)" != 1 ] || /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; }

do_check(){
  echo "== Mac"
  echo "INFO  macOS $(sw_vers -productVersion), $(sysctl -n machdep.cpu.brand_string), $(($(sysctl -n hw.memsize)/1073741824)) GB RAM"
  if [ "$(sysctl -n hw.optional.arm64 2>/dev/null)" = 1 ]; then
    rosetta_ok && pass "Rosetta 2 works" || fail "Rosetta 2 missing. Run: softwareupdate --install-rosetta --agree-to-license"
  else warn "Intel Mac: Rosetta is not needed, but this fix was only tested on Apple Silicon"; fi
  local free; free=$(df -g "$HOME" | awk 'NR==2{print $4}')
  [ "${free:-0}" -ge 10 ] && pass "$free GB disk space free" || warn "Only ${free:-?} GB free; the installed app needs about 7 GB"
  echo "== Porting Kit"
  local pk="" a
  for a in "/Applications/Porting Kit.app" "$HOME/Applications/Porting Kit.app"; do [ -d "$a" ] && pk="$a"; done
  [ -n "$pk" ] && pass "Porting Kit $(/usr/bin/plutil -extract CFBundleShortVersionString raw -o - "$pk/Contents/Info.plist" 2>/dev/null)" \
    || fail "Porting Kit not in Applications. Get it from https://www.portingkit.com"
  if ! find_app; then fail "No Rise of Nations app found. Install it from Porting Kit's library, or pass --app"; return; fi
  pass "Game app: $APP"
  echo "INFO  Wine engine: $(cat "$S/wine/version" 2>/dev/null || echo unknown)"
  echo "== Steam and game files"
  [ -f "$ST/Steam.exe" ] || [ -f "$ST/steam.exe" ] && pass "Windows Steam installed" || fail "Windows Steam missing. Reinstall the game app in Porting Kit"
  local m="$ST/steamapps/appmanifest_$APPID.acf" f miss=""
  if [ -f "$m" ]; then
    grep -q '"StateFlags"[[:space:]]*"4"' "$m" && pass "Steam reports the game fully installed (build $(awk -F'"' '/"buildid"/{print $4}' "$m"))" || fail "Steam has not finished installing or updating the game"
  else fail "Steam has no install record. Install the game in the Steam inside the app, not Mac Steam"; fi
  for f in riseofnations.exe patriots.exe d3dgl.dll d3dcompiler_46.dll d3dcompiler_47.dll steam_api.dll dssl.dll wmstubber.dll \
    CrossplayNetLib.dll CrossplayProxy.dll PartyWin.dll PlayFabMultiplayerWin.dll cpprest140_2_9.dll cell_v140_Release_Win32_wide_4_0.dll \
    boringssl.dll signalrclient.dll protobuf_lite.dll dbghelp.dll avutil-ttv-51.dll swresample-ttv-0.dll libmp3lame-ttv.dll libmfxsw32.dll \
    art conquest Data mapstyles scenario shaders sounds "terrain art" tribes; do [ -s "$G/$f" ] || [ -d "$G/$f" ] || miss="$miss $f,"; done
  [ -z "$miss" ] && pass "All expected game files are present" || fail "Missing game files:$miss use Steam > game Properties > Installed Files > Verify integrity"
  miss=""
  for f in msvcp100 msvcp110 msvcp120 msvcp140 vcruntime140 concrt140 ucrtbase msxml3 d3dcompiler_47 d3dx9_43 dsound dmusic dmime dmloader dmsynth dswave; do
    [ -s "$SW/$f.dll" ] || miss="$miss $f"; done
  [ -z "$miss" ] && pass "Windows runtime files are present" || fail "Missing Windows files:$miss (see 'Missing Windows files' in SKILL.md)"
  echo "== Graphics fix"
  local v k
  v=0; for k in D3DMETAL D3DMETAL_FORCE; do case "$(plget $k)" in 1|true) v=1;; esac; done
  [ $v = 0 ] && pass "D3DMetal is off" || fail "D3DMetal is on, but it cannot run this 32-bit game"
  miss=""; for f in d3d11 d3d10core dxgi; do [ -e "$G/$f.dll" ] && miss="$miss $f.dll"; done
  [ -z "$miss" ] && pass "No DXVK leftovers in the game folder" || fail "Graphics DLLs in the game folder would override DXMT:$miss"
  grep -a -q macdrv_functions "$W/x86_64-unix/winemac.so" 2>/dev/null && pass "Wine engine supports DXMT" || fail "This Wine engine lacks the hook DXMT needs. Tested engine: WS12WineSikarugir10.0_3"
  miss=""; for f in $DXMT_DLLS; do for a in "$W/i386-windows" "$SW"; do [ "$(sha "$a/$f.dll")" = "$(dxmt_sha $f)" ] || { miss="$miss $f"; break; }; done; done
  [ "$(sha "$W/x86_64-unix/winemetal.so")" = "$(dxmt_sha so)" ] || miss="$miss winemetal.so"
  [ -z "$miss" ] && pass "DXMT $DXMT_VER installed" || fail "DXMT $DXMT_VER not fully installed:$miss"
  miss=""; for f in $AUDIO_DLLS; do [ -f "$SW/$f.dll" ] && case "$(peinfo "$SW/$f.dll")" in "nonx native") miss="$miss $f";; esac; done
  [ -z "$miss" ] && pass "Audio DLLs have NX_COMPAT" || fail "Audio DLLs without NX_COMPAT (causes the blank screen):$miss"
  miss=""; for f in "$G"/*.dll "$G/riseofnations.exe"; do [ -f "$f" ] && case "$(peinfo "$f")" in "nonx native") miss="$miss $(basename "$f")";; esac; done
  [ -z "$miss" ] || echo "INFO  Game-folder files without NX_COMPAT (only matters if 'test' says they load):$miss"
  f=$(ini)
  if [ -z "$f" ]; then echo "INFO  No rise2.ini yet; the game creates it on first launch"
  else
    v="$(inival "$f" 'Windowed Width') $(inival "$f" 'Windowed Height')"
    if [ "$(inival "$f" Fullscreen)" != 1 ]; then echo "INFO  Windowed mode, size $v"
    elif [ "$v" = "$(screen)" ]; then pass "Fullscreen size matches the screen ($v)"
    else warn "Fullscreen size is $v but the screen is $(screen): the picture may be zoomed in and cropped. Run 'fullscreen on'"; fi
  fi
}

need_app(){ find_app || die "No Rise of Nations app found. Run 'check' first or pass --app."; }
need_closed(){ local i; for i in 1 2 3 4 5; do pgrep -f "$1" >/dev/null || return 0; sleep 1; done; die "$2"; }
begin(){ BK="$BROOT/$(date +%Y%m%d-%H%M%S)-$1"; mkdir -p "$BROOT" && mkdir "$BK" || die "Cannot create backup folder"; echo "$APP" > "$BK/app"; : > "$BK/changes"; }
# save REL: back up Contents/REL, or record that it did not exist.
save(){ if [ -e "$C/$1" ]; then mkdir -p "$BK/files/$(dirname "$1")" && cp -p "$C/$1" "$BK/files/$1" && echo "restore|$1" >> "$BK/changes"
  else echo "delete|$1" >> "$BK/changes"; fi || die "Backup failed for $1"; }
# put SRC REL: replace through a new file, never writing into one that may be in use.
put(){ cp "$1" "$C/$2.new" && mv -f "$C/$2.new" "$C/$2" || die "Could not write $2. Run 'undo'."; }
nxfix(){ save "$1"; cp -p "$C/$1" "$C/$1.new" && setnx "$C/$1.new" && mv -f "$C/$1.new" "$C/$1" || die "Could not patch $1. Run 'undo'."; }
finish(){ if [ -s "$BK/changes" ]; then echo "Backup: $BK"; else rm -f "$BK/app" "$BK/changes"; rmdir "$BK"; echo "Nothing needed changing."; fi; }

do_fix(){
  need_app
  rosetta_ok || die "Install Rosetta first: softwareupdate --install-rosetta --agree-to-license"
  [ -f "$G/riseofnations.exe" ] || die "The game is not installed in this app yet."
  grep -a -q macdrv_functions "$W/x86_64-unix/winemac.so" 2>/dev/null || die "This Wine engine does not support DXMT. Tested: WS12WineSikarugir10.0_3."
  need_closed "$PROCS" "Quit the game and Steam (and other Wine apps) first, then run this again. Nothing was changed."
  local f a X need=0
  for f in $DXMT_DLLS; do for a in "$W/i386-windows" "$SW"; do [ "$(sha "$a/$f.dll")" = "$(dxmt_sha $f)" ] || need=1; done; done
  [ "$(sha "$W/x86_64-unix/winemetal.so")" = "$(dxmt_sha so)" ] || need=1
  if [ $need = 1 ]; then
    TMPD=$(mktemp -d) || die "No temporary folder"
    echo "Downloading DXMT $DXMT_VER (35 MB)..."
    curl -fL --progress-bar -o "$TMPD/dxmt.tar.gz" "$DXMT_URL" || die "Download failed. Nothing was changed."
    [ "$(sha "$TMPD/dxmt.tar.gz")" = "$DXMT_SHA" ] || die "Checksum mismatch, so the download was not used. Nothing was changed."
    mkdir "$TMPD/x" && tar -xzf "$TMPD/dxmt.tar.gz" -C "$TMPD/x" || die "Could not unpack DXMT"
    X="$TMPD/x/$DXMT_VER"
  fi
  begin fix
  local on=0; for f in D3DMETAL D3DMETAL_FORCE; do case "$(plget $f)" in 1|true) on=1;; esac; done
  if [ $on = 1 ]; then save Info.plist
    for f in D3DMETAL D3DMETAL_FORCE; do /usr/bin/plutil -replace $f -integer 0 "$PL" || die "Could not edit Info.plist. Run 'undo'."; done; echo "D3DMetal turned off"; fi
  local GR="${G#$C/}" SR="${SW#$C/}" WR="${W#$C/}"
  for f in d3d11 d3d10core dxgi; do [ -e "$G/$f.dll" ] && { save "$GR/$f.dll"; rm "$G/$f.dll"; echo "Moved $f.dll out of the game folder (kept in backup)"; }; done
  if [ $need = 1 ]; then
    for f in $DXMT_DLLS; do for a in "$WR/i386-windows" "$SR"; do save "$a/$f.dll"; put "$X/i386-windows/$f.dll" "$a/$f.dll"; done; done
    save "$WR/x86_64-unix/winemetal.so"; put "$X/x86_64-unix/winemetal.so" "$WR/x86_64-unix/winemetal.so"
    echo "DXMT $DXMT_VER installed for 32-bit programs"
  fi
  for f in $AUDIO_DLLS; do [ -f "$SW/$f.dll" ] && case "$(peinfo "$SW/$f.dll")" in "nonx native") nxfix "$SR/$f.dll"; echo "NX_COMPAT set on $f.dll";; esac; done
  finish; echo; do_check
}

do_patch(){
  need_app; [ -f "$1" ] || die "No such file: $1"
  local full; full="$(cd "$(dirname "$1")" && pwd -P)/$(basename "$1")"; local cr; cr="$(cd "$C" && pwd -P)"
  case "$full" in "$cr"/*) ;; *) die "That file is not inside $APP";; esac
  need_closed "$PROCS" "Quit the game and Steam first."
  case "$(peinfo "$full")" in "nx "*) echo "Already has NX_COMPAT."; return;; "nonx "*) ;; *) die "Not a 32-bit Windows program file.";; esac
  begin patch; nxfix "${full#$cr/}"; echo "NX_COMPAT set on $(basename "$full")"; finish
}

do_test(){
  need_app
  pgrep -f '[Ss]team\.exe' >/dev/null || die "Open the game app and sign in to its Steam window first."
  pgrep -f "$GAMEPROCS" >/dev/null && die "The game or its launcher is already open. Quit it first."
  local L i J code="" errs w p bad=""
  L=$(mktemp -d "${TMPDIR:-/tmp}/ron-test.XXXXXX") || die "No temporary folder"
  echo "Opening the game for about 30 seconds. Do not click anything."
  cd "$G" || die "Game folder missing"
  export WINEPREFIX="$P" WINEESYNC=1 WINEMSYNC=1 SteamAppId=$APPID SteamGameId=$APPID DXMT_LOG_LEVEL=info DXMT_LOG_PATH="$L" WINEDEBUG=+loaddll
  export DYLD_FALLBACK_LIBRARY_PATH="$C/Frameworks/moltenvkcx:$S/wine/lib:$C/Frameworks:/usr/lib"
  "$S/wine/bin/wine64" riseofnations.exe > "$L/wine.log" 2>&1 & J=$!
  for i in $(seq 1 30); do sleep 1; kill -0 $J 2>/dev/null || { wait $J; code=$?; break; }; done
  if [ -z "$code" ]; then pkill -f 'riseofnations\.exe'; wait $J 2>/dev/null; pass "Game ran for 30 s without crashing (test copy closed)"
  else fail "Game closed by itself after ${i}s (exit code $code)"; fi
  grep -q -i 'winemetal.dll.*builtin' "$L/wine.log" && pass "DXMT was used" || fail "DXMT was not loaded"
  grep -q 'Using feature level' "$L/wine.log" && pass "Direct3D started" || fail "Direct3D did not start"
  errs=$(grep -c 'Device error' "$L/wine.log")
  [ "$errs" = 0 ] && pass "0 graphics errors" || { fail "$errs graphics errors. First one:"; grep -m1 'Device error' "$L/wine.log" | cut -c1-220; }
  w=$(sed -n 's/.*Setting display mode: \([0-9]*\)x\([0-9]*\)@.*/\1 \2/p' "$L/wine.log" | tail -1)
  if [ -n "$w" ]; then [ "$w" = "$(screen)" ] && pass "Fullscreen uses the screen's own size ($w)" || fail "Fullscreen switched the display to $w, but the screen is $(screen). Run 'fullscreen on'"; fi
  while IFS= read -r w; do
    p="$P/drive_c/$(printf %s "$w" | sed -E 's#\\\\#/#g; s#^[A-Za-z]:/##; s#^[Ww]indows/[Ss]ystem32/#windows/syswow64/#')"
    [ -f "$p" ] && case "$(peinfo "$p")" in "nonx "*) bad="$bad
        $p";; esac
  done < <(sed -n 's/.*Loaded L"\(.*\)" at .*: native.*/\1/p' "$L/wine.log" | sort -u)
  [ -z "$bad" ] && pass "Every loaded native DLL has NX_COMPAT" || fail "Loaded without NX_COMPAT (run 'fix', or 'patch-dll' on each):$bad"
  grep -E '^err:|Unhandled exception' "$L/wine.log" | grep -v 'Device error' | cut -c1-200 | sort -u | head -8
  echo "Log: $L/wine.log"
}

do_full(){
  need_app; local v f
  case "$1" in on) v=1;; off) v=0;; *) die "Use: fullscreen on|off";; esac
  need_closed "$GAMEPROCS" "Quit the game first; it rewrites this file when it closes."
  f=$(ini); [ -n "$f" ] || die "No settings file yet. Start the game once first."
  grep -q '^Fullscreen=' "$f" || die "No Fullscreen line in $f"
  local w h sw sh; w=$(inival "$f" 'Windowed Width'); h=$(inival "$f" 'Windowed Height')
  read -r sw sh <<< "$(screen)"
  case "$sw$sh" in ""|*[!0-9]*) die "Could not read the screen size. Nothing was changed.";; esac
  # In fullscreen the game uses its saved window size as the display mode.
  if [ $v = 1 ]; then w=$sw; h=$sh
  elif [ "$w $h" = "$sw $sh" ]; then w=$((sw*8/10)); h=$((sh*8/10)); fi
  begin fullscreen; save "${f#$C/}"
  sed -i '' -e "s/^Fullscreen=[01]/Fullscreen=$v/" -e "s/^Windowed Width=[0-9]*/Windowed Width=$w/" -e "s/^Windowed Height=[0-9]*/Windowed Height=$h/" "$f" || die "Could not edit $f. Run 'undo'."
  echo "Fullscreen is now $1, size ${w}x$h."; finish
}

do_undo(){
  local b act rel
  b=$(find "$BROOT" -mindepth 1 -maxdepth 1 -type d ! -name '*.undone' 2>/dev/null | sort | tail -1)
  [ -n "$b" ] && [ -f "$b/changes" ] || die "No backup to undo in $BROOT"
  APP=$(cat "$b/app"); need_app
  need_closed "$PROCS" "Quit the game and Steam first."
  while IFS='|' read -r act rel; do
    case "$rel" in ""|/*|*..*) die "Bad entry in $b/changes";; esac
    if [ "$act" = restore ]; then cp -p "$b/files/$rel" "$C/$rel.new" && mv -f "$C/$rel.new" "$C/$rel" || die "Could not restore $rel"
    else rm -f "$C/$rel"; fi
  done < "$b/changes"
  mv "$b" "$b.undone"; echo "Reverted $(basename "$b"). Backup kept at $b.undone"
}

CMD="${1:-help}"; [ $# -gt 0 ] && shift; ARG=""
while [ $# -gt 0 ]; do case "$1" in --app) [ $# -ge 2 ] || die "--app needs a path"; APP="$2"; shift 2;; *) ARG="$1"; shift;; esac; done
case "$CMD" in
  check) do_check;; fix) do_fix;; test) do_test;; patch-dll) [ -n "$ARG" ] || die "Give a DLL path"; do_patch "$ARG";;
  fullscreen) do_full "$ARG";; undo) do_undo;; help|-h|--help) usage; exit 0;; *) usage; exit 1;; esac
case "$CMD" in check|fix|test) echo; echo "Result: $FAILS failed, $WARNS warnings"; [ $FAILS = 0 ];; esac
