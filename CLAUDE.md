# Command & Conquer

World of Warcraft: Forever add-on: a radial call wheel for battlegrounds (hold a key, flick, release: the call goes to /bg). Owner: Dany (GitHub `silentdany`). The README, in French, describes the wheel and the repository. The website is a separate repository, `silentdany/cnc-site`; it runs the add-on's own files, downloaded from `main` at each build.

## Rules

1. **No test session for Dany.** Dany has little time to play. Everything is checked outside the game or recorded silently while playing. Never ask for manual test steps, a command to type or a second player.
2. **One file to send.** `tools/CnC.cmd` (double-click) makes `CommandAndConquer-rapport.txt` and installs the latest version. Anything new worth knowing goes in that file, not in another tool. After an update the game must be closed and started again: it lists the add-on files at startup, `/reload` does not see added or removed ones (warning "Couldn't open ...", 23/12/2026).
3. **The probe is silent.** `probe/CnCProbe` prints nothing, shows nothing, sends nothing, and changes nothing of the add-on or of the game. Debug output goes to SavedVariables, never to the chat.
4. **This repository is public.** No player name, chat text or account name in the probe's file, in clips or in tests. Never commit a report file.
5. **Hidden values.** In battlegrounds the game hides chat texts and more from add-ons. The probe checks `P.CanUse` before using any value from an event or a unit.
6. **Secure code.** Attributes of the wheel change only out of combat. Only the player's key release sends a call.
7. `CommandAndConquer/*.lua` also runs on the website: anything new from the WoW API needs a guard, or an emulation in `tools/sim/wowemu.lua`.
8. **Publishing**: `docs/CURSEFORGE.md`. A tag `v*` goes live: never push one without Dany's yes. Licence GPL-3.0; the notice about Electronic Arts stays (`CREDITS.md`, page of the project).

## When Dany sends a report

    lua5.1 tools/probe_report.lua <file> --clips > docs/PROBE_RESULTS.md
    lua5.1 tools/probesim.lua

Read the answers, the errors, the use of the wheel and the clips. A clip that ends differently in the emulated game shows either a bug or something the emulation gets wrong: fix that one, and keep the clip as a test. Delete the clips that teach nothing. Then answer Dany in plain French: what went wrong, what is fixed.

## Checks (all in CI)

- `lua5.1 tools/wheelsim.lua`: the wheel. Same in Lua 5.4: `npm ci --prefix tools && node tools/websim-check.mjs`.
- `lua5.1 tools/probesim.lua` (`--show` prints a sample report): the probe, the report, the clips.
- `lua5.1 tools/clientcheck.lua`: our code against Blizzard's description of the client. After using a new game function, and on each new client build, run `tools/client_api.lua` (how: at the top of the file).
- `.github/workflows/windows.yml`: `CnC.cmd` and `update-cnc.bat` on a real Windows.

Say what was checked, and what only the live game can still tell. The probe should be able to tell it: if not, add a question to `probe/CnCProbe/Tests.lua` and its answer to `tools/probe_report.lua`.
