# Probe results

Written by `tools/probe_report.lua`. NOT SEEN means the situation did not come up while playing. Nothing to do: it will.

## Client 1.60.1.71619 (frFR), add-on 0.11.3

9 sessions, 190 results, 20 clips.

| ID | Question | Answer | Detail |
|---|---|---|---|
| B01 | Battleground recognised, right wheel | YES | WSG by instanceID, wheel WSG (instanceID 489, name Goulet des Chanteguerres, zone Goulet des Chanteguerres, map 1460); AV by instanceID, wheel WSG (instanceID 30, name Vallée d'Alterac, zone Vallée d'Alterac, map 1459) |
| B02 | Calls reach /bg | YES | 9 calls: 0 read back, 9 followed by a hidden line (maybe not ours), 0 never seen, 0.2 s on average |
| B02 | Practice calls reach the player | YES | 14 calls: 14 read back, 0 followed by a hidden line (maybe not ours), 0 never seen, 0.2 s on average [with 71619, probe 1.0.0, add-on 0.11.1] |
| B03 | Pings accepted, carrier shown | YES | no error: 4 of 4 |
| B03 | Pings accepted, no carrier shown | YES | no error: 1 of 1 |
| B03 | Who is pinged | YES | the carrier, seen in the chat: 4; nobody: 1 |
| B04 | Carriers are units | YES | arena2: friend true, me false, name readable, class readable, health secret; arena1: friend false, me false, name readable, class secret, health secret |
| B05 | State of the bases readable | YES | Cimetière Foudrepique (1208) at 0.492 0.148: 15; Cimetière Loup-de-Givre (1210) at 0.493 0.768: 13; Fortin sud de Dun Baldar (1249) at 0.439 0.182: 11; Fortin nord de Dun Baldar (1250) at 0.451 0.148: 11; Fortin de l'Aile de glace (1251) at 0.505 0.307: 11; Tour de Glace-sang (1252) at 0.485 0.583: 10; Tour de la halte (1254) at 0.502 0.653: 10; Tour Loup-de-Givre orientale (1255) at 0.493 0.845: 10; Fortin de Gîtepierre (1347) at 0.528 0.441: 11; Poste de secours Foudrepique (1348) at 0.425 0.158: 15; Cimetière de Glace-sang (1349) at 0.516 0.572: 13; Cimetière de Gîtepierre (1350) at 0.518 0.361: 15; Hutte de guérison Loup-de-Givre (1351) at 0.493 0.885: 13; Mine de Froide-dent (1359) at 0.466 0.720: 1; Mine de Gouffrefer (1384) at 0.498 0.101: 1; Tour Loup-de-Givre occidentale (1527) at 0.483 0.844: 10; Cimetière des neiges (1682) at 0.447 0.456: 8 |
| B06 | Position of the flag readable | MIXED | map 1460, flag 1: readable; map 1460, flag 2: readable; map 1460, flag 1: nothing; map 1459, flag 1: readable; map 1459, flag 2: readable |
| B07 | Own position readable | NO | map 1460: <nil>; map 1459: <nil> |
| B08 | What the game restricts | SEEN | outside: nothing, chat locked false; battleground: PvPMatch Map Chat, chat locked true; battleground: Combat PvPMatch Map Chat, chat locked true; battleground: Map, chat locked false |
| B09 | Every icon of the wheel exists | YES | 24 icons |
| B10 | Secure timers (hover, undo) | NO | UnitIsUnit false, UnitExists true |
| B11 | Every event exists, camera freed by the wheel | YES | missing events: none, camera functions: true |
| B12 | Wheel key bound | YES | screen 2133 x 1200, wheel size 1, pings true, experimental false |

### Use of the wheel

- **WSG**: sent 31, cancel 6, none 2; 2.2 s per call; most used: FC 6, EFC-6 3, WARN-1-2 3, FC-2 2, DEF-6-6 2, WARN-1-5 2, EFC 1, EFC-1 1, EFC-1-1 1, EFC-4 1, EFC-5-1 1, ATTACK-2-1 1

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
17. lua-error, WSG wheel: Couldn't open Interface/AddOns/CnCProbe/Bindings.xml
18. cancelled, WSG wheel: 1
19. cancelled, WSG wheel: 5-6
20. cancelled, WSG wheel: 2-3-2

### Errors

- 8 x (lua) Couldn't open Interface/AddOns/CnCProbe/Bindings.xml

## Journal of the add-on (last 400 lines)

- **Unknown (before 0.9.2)**: 3 games, 0 calls, 1 cancelled
- **Arathi Basin**: 3 games, 16 calls, 7 cancelled
  - most sent: ATTACK: 5 go take BLACKSMITH (3); WARN: 3 enemies coming at STABLES (3); WARN: 3 enemies coming at BLACKSMITH (2); ATTACK: 3 go take LUMBER MILL (1); DEF: 5 defend BLACKSMITH (1); DEF: defend BLACKSMITH (1); HELP: need 5 more at BLACKSMITH (1); WARN: 2 enemies coming at FARM (1)
- **Warsong Gulch**: 6 games, 71 calls, 14 cancelled
  - most sent: FC: escort our carrier (18); EFC: their flag carrier is at OUR TUNNEL (7); EFC: their flag carrier is at ETUNNEL (5); EFC: attack their flag carrier (4); EFC: their flag carrier is at EGY (3); EFC: their flag carrier is at MID (3); TAKE: emergency, take their flag now (3); WARN: ERAMP clear (3)
  - cancelled, then sent within 10 s: 2 then TAKE: emergency, take their flag now (2); 1-5 then FC: escort our carrier (1); 2-3-2 then WARN: OUR FLAG ROOM clear (1); 3 then EFC: their flag carrier is at ERAMP (1); 4-3 then FC: escort our carrier (1); 5 then WARN: EFR clear (1)
- **Alterac Valley**: 15 games, 0 calls, 1 cancelled
- **Darkspear Islands**: 1 games, 0 calls, 0 cancelled
