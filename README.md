# Rise of Nations on Mac: fix for blank screens and DirectX crashes

For Rise of Nations: Extended Edition (Steam) running through Porting Kit. You need your own copy of the game.

## With Claude Code

1. Unzip this folder.
2. Move it to `~/.claude/skills/`, so that you have `~/.claude/skills/rise-of-nations-mac/SKILL.md`:
   ```
   mkdir -p ~/.claude/skills && mv ~/Downloads/rise-of-nations-mac ~/.claude/skills/
   ```
3. Start Claude Code and type `/rise-of-nations-mac`, or say "Rise of Nations shows a blank screen on my Mac".

## Without Claude

Quit the game and its Steam window, then run these in Terminal from inside this folder:

```
softwareupdate --install-rosetta --agree-to-license
bash scripts/ron.sh check
bash scripts/ron.sh fix
```

Then open the game and click Play. To reverse the fix: `bash scripts/ron.sh undo`.

`SKILL.md` has the full instructions, including how to install the game from scratch. The fix downloads DXMT from its official GitHub page and backs up every file it changes.
