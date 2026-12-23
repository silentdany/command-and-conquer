# Probe results

Written by `tools/probe_report.lua`. NOT SEEN means the situation did not come up while playing. Nothing to do: it will.

## Client 1.60.1.71619 (frFR), add-on 0.11.2

7 sessions, 138 results, 16 clips.

| ID | Question | Answer | Detail |
|---|---|---|---|
| B01 | Battleground recognised, right wheel | YES | DI by instanceID, wheel DI (instanceID 2997, name Îles des Sombrelances, zone Îles des Sombrelances, map 2524) |
| B02 | Calls reach /bg | MIXED | 8 calls: 0 read back, 7 followed by a hidden line (maybe not ours), 1 never seen, 0.2 s on average [with 71619, probe 1.0.0, add-on 0.11.1] |
| B02 | Practice calls reach the player | YES | 14 calls: 14 read back, 0 followed by a hidden line (maybe not ours), 0 never seen, 0.2 s on average [with 71619, probe 1.0.0, add-on 0.11.1] |
| B03 | Pings accepted, carrier shown | YES | no error: 8 of 8 [with 71619, probe 1.0.0, add-on 0.11.1] |
| B03 | Pings accepted, no carrier shown | YES | no error: 3 of 3 [with 71619, probe 1.0.0, add-on 0.11.1] |
| B03 | Who is pinged | NOT SEEN |  |
| B04 | Carriers are units | YES | friend false, me false, name readable, class secret, health secret |
| B05 | State of the bases readable | YES | Camp (8768) at 0.421 0.624: 31; Ruines (8771) at 0.612 0.621: 217; Tour abandonnée (8772) at 0.616 0.452: 150; Crique de l’Épave (8773) at 0.415 0.434: 145; Bannière des Sombrelances (8774) at 0.511 0.524: 45; Ruines (8771) at 0.612 0.621: 219; Camp (8768) at 0.421 0.624: 34; Crique de l’Épave (8773) at 0.415 0.434: 147; Crique de l’Épave (8773) at 0.415 0.434: 149; Ruines (8771) at 0.612 0.621: 216; Tour abandonnée (8772) at 0.616 0.452: 154; Camp (8768) at 0.421 0.624: 35; Crique de l’Épave (8773) at 0.415 0.434: 148; Tour abandonnée (8772) at 0.616 0.452: 153 |
| B06 | Position of the flag readable | YES | map 2524, flag 1: readable; map 2524, flag 2: readable |
| B07 | Own position readable | NO | map 2524: <nil> |
| B08 | What the game restricts | SEEN | outside: nothing, chat locked false; battleground: PvPMatch Map Chat, chat locked true |
| B09 | Every icon of the wheel exists | YES | 24 icons |
| B10 | Secure timers (hover, undo) | NO | UnitIsUnit false, UnitExists true |
| B11 | Every event exists, camera freed by the wheel | YES | missing events: none, camera functions: true |
| B12 | Wheel key bound | YES | screen 2133 x 1200, wheel size 1, pings true, experimental false |

### Use of the wheel

- **WSG**: sent 22, cancel 2, none 2; 1.9 s per call; most used: FC 3, EFC-6 2, FC-2 2, DEF-6-6 2, WARN-1-2 2, EFC 1, EFC-1-1 1, EFC-4 1, EFC-5-1 1, ATTACK-2-1 1, ATTACK-2-6 1, FC-1-3 1

### Clips

1. lua-error, WSG wheel: Couldn't open Interface/AddOns/CnCProbe/Bindings.xml
2. corrected (then corrected, corrected), WSG wheel: ATTACK: everyone attack EROOF > WARN: 1 enemy coming at OUR FLAG ROOM
3. corrected (then corrected), WSG wheel: TAKE: emergency, take their flag now > DEF: 5 defend OUR TUNNEL
4. corrected (then corrected, corrected, corrected), WSG wheel: EFC: their flag carrier is at EFR > WARN: 1 enemy at ETUNNEL
5. corrected (then corrected), WSG wheel: CAP: emergency, our flag is home, cap now > EFC: their flag carrier is at EGY
6. corrected (then corrected), WSG wheel: FC: escort our carrier, OUR GRAVEYARD > DEF: 5 defend OUR TUNNEL
7. lua-error, WSG wheel: Couldn't open Interface/AddOns/CnCProbe/Bindings.xml
8. lua-error, WSG wheel: Couldn't open Interface/AddOns/CnCProbe/Bindings.xml
9. lua-error, WSG wheel: Couldn't open Interface/AddOns/CnCProbe/Bindings.xml
10. lua-error, WSG wheel: Couldn't open Interface/AddOns/CnCProbe/Bindings.xml
11. lua-error, WSG wheel: Couldn't open Interface/AddOns/CnCProbe/Bindings.xml
12. call-lost, WSG wheel: EFC: their flag carrier is at OUR TUNNEL
13. shifted, WSG wheel:  r2:0,-18
14. cancelled, WSG wheel: 5
15. cancelled, WSG wheel: 4-3
16. lua-error, WSG wheel: Couldn't open Interface/AddOns/CnCProbe/Bindings.xml

### Errors

- 7 x (lua) Couldn't open Interface/AddOns/CnCProbe/Bindings.xml

## Journal of the add-on (last 400 lines)

- **Unknown (before 0.9.2)**: 4 games, 0 calls, 2 cancelled
- **Arathi Basin**: 3 games, 16 calls, 7 cancelled
  - most sent: ATTACK: 5 go take BLACKSMITH (3); WARN: 3 enemies coming at STABLES (3); WARN: 3 enemies coming at BLACKSMITH (2); ATTACK: 3 go take LUMBER MILL (1); DEF: 5 defend BLACKSMITH (1); DEF: defend BLACKSMITH (1); HELP: need 5 more at BLACKSMITH (1); WARN: 2 enemies coming at FARM (1)
- **Warsong Gulch**: 5 games, 62 calls, 11 cancelled
  - most sent: FC: escort our carrier (15); EFC: their flag carrier is at OUR TUNNEL (6); EFC: their flag carrier is at ETUNNEL (5); EFC: attack their flag carrier (4); EFC: their flag carrier is at EGY (3); EFC: their flag carrier is at MID (3); TAKE: emergency, take their flag now (3); WARN: ERAMP clear (3)
  - cancelled, then sent within 10 s: 2 then TAKE: emergency, take their flag now (2); 1-5 then FC: escort our carrier (1); 3 then EFC: their flag carrier is at ERAMP (1); 4-3 then FC: escort our carrier (1); 5 then WARN: EFR clear (1)
- **Alterac Valley**: 14 games, 0 calls, 1 cancelled
- **Darkspear Islands**: 1 games, 0 calls, 0 cancelled
