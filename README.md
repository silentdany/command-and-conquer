# Command & Conquer

Add-on WoW: Forever (interface 16001) pour lancer des calls en Warsong Gulch, en Arathi Basin et aux îles Darkspear avec une roue radiale.
Tout l'add-on est en anglais pour le moment.

**Geste : tenir la touche, glisser, relâcher.** Version 0.11.0 (roue des îles Darkspear et icônes du jeu, 23/12/2026 ; roue Arathi Basin, 20/12/2026 ; Goulet : retours de jeu de Dany du 04/12 puis du 07/12/2026, sur la refonte 0.8 du 19/11) : tout tourne autour des deux porteurs, plus des ordres très simples.

1. Tenir la touche de la roue : la roue s'ouvre sous le curseur.
2. Étape 1, 5 cases en pentagone : **EFC** (leur porteur, en haut), **ATTACK** (haut droite), **FC** (notre porteur, bas droite), **DEF** (bas gauche), **WARN** (haut gauche, ex INC). Attaque à droite, défense à gauche, urgence en haut.
3. Étape 2, les lieux en « pyramide », même disposition partout : salle du drapeau en haut, toit en haut à droite, rampe en bas à droite, mid en bas, cimetière (GY) en bas à gauche, tunnel en haut à gauche.
4. Relâcher : le message part en /bg (dans les BG qui ont leur roue ; ailleurs, il est chuchoté à soi-même, voir plus bas). Seuls les calls sur les porteurs (EFC, FC) ajoutent un ping (depuis la 0.9.1 : un ordre sur un lieu pinguait un ennemi au hasard). Le ping vise le porteur lui-même, sans le cibler (0.11.3 : le jeu montre les deux porteurs comme `arena1` et `arena2`, la macro prend celui du bon camp) ; si le jeu ne le montre pas, il vise ta cible.
5. Annuler : relâcher avec le curseur dans l'**anneau rouge** autour de la roue, à n'importe quelle étape. Rien ne part (ni message, ni ping). L'anneau, discret, s'allume et grossit quand le curseur y entre.

**Quel BG** : l'add-on reconnaît le BG en entrant (instanceID, sinon le nom anglais ou français) et prend la roue qui va avec : Goulet, Arathi (0.10) ou îles Darkspear (0.11). Dans les trois, les calls partent en /bg. En Alterac, à Gilnéas ou dans un BG inconnu (pas de roue), rien ne part en /bg : les calls sont chuchotés à soi-même et le chat le dit. Hors BG, `/cnc map wsg|ab|di` choisit la roue d'entraînement. Les IDs viennent des fichiers du client Forever (489, 529, 2997, 30, 3005) ; le rapport note celui lu en entrant.

### Roue Arathi Basin (0.10)

Pas de drapeau à porter : ni EFC, ni FC, ni côté (une base change de main pendant la partie, son anneau reste bronze). Mêmes réflexes qu'au Goulet : ATTACK en haut à droite, DEF en bas à gauche, WARN en haut à gauche (avec son 0 = « clear »), donc les touches directes 2, 4 et 5 font la même chose sur les deux cartes.

1. Étape 1 : **RETAKE** en haut (ils sont en train de la prendre), **ATTACK** haut droite, **HELP** bas droite (on se bat à une base, venez), **DEF** bas gauche, **WARN** haut gauche.
2. Étape 2, les 5 bases placées comme sur la carte, nord en haut pour les deux factions (comme la minicarte) : **BS** en haut (le centre est la zone morte), **GM** haut droite (NE), **FARM** bas droite (SE), **LM** bas gauche (SO), **ST** haut gauche (NO).
3. Étape optionnelle : le nombre (ALL, 1, 2, 3, 5 ; WARN : 0 = clear). Aucun ping (pas de porteur).

| Action | Base | Avec un nombre |
|---|---|---|
| RETAKE | `RETAKE: they are capping LUMBER MILL, retake it now` | `RETAKE: 2 retake LUMBER MILL now` |
| ATTACK | `ATTACK: go take GOLD MINE` | `ATTACK: 3 go take GOLD MINE`, `ATTACK: everyone go take GOLD MINE` |
| HELP | `HELP: fighting at FARM, need help` | `HELP: need 2 more at FARM`, `HELP: everyone come to FARM` |
| DEF | `DEF: defend STABLES` | `DEF: 2 defend STABLES` |
| WARN | `WARN: enemies coming at BLACKSMITH` | `WARN: 3 enemies coming at BLACKSMITH`, **0** : `WARN: BLACKSMITH clear` |

Depuis la 0.11, toute la roue a les **icônes du jeu** (sorts et hauts faits), rondes et en couleur. Un anneau dit le côté : bleu = à nous, rouge = à eux, bronze = pas de côté. L'add-on les lit dans le jeu par leur numéro de fichier (`ns.ICONS` dans `Data.lua`), il n'en embarque aucune copie.

Détails et sources : [docs/recherche-arathi.md](docs/recherche-arathi.md).

### Roue des îles Darkspear (0.11)

Quatre bases à tenir et un drapeau neutre au centre, à rapporter dans une de nos bases. L'étape 1 est **la même qu'au Goulet** (EFC, ATTACK, FC, DEF, WARN) ; l'étape 2 place les lieux comme sur la carte, nord en haut : **MID** (le drapeau) en haut, **TOWER** haut droite (NE), **RUINS** bas droite (SE), **CAMP** bas gauche (SO), **COVE** haut gauche (NO). Pas de côté.

| Action | Sans lieu | Avec un lieu | Avec un nombre |
|---|---|---|---|
| EFC | `EFC: attack their flag carrier` + ping | `EFC: their flag carrier is at RUINS` + ping | — |
| ATTACK | — | `ATTACK: go take ABANDONED TOWER` | `ATTACK: everyone go take MID` |
| FC > DEF | `FC: escort our carrier` + ping | `FC: escort our carrier, CAMP` + ping | — |
| FC > TAKE | `TAKE: the flag is free, take it now` | — | — |
| FC > CAP | `CAP: bring the flag to one of our bases` | `CAP: bring the flag to SHIPWRECK COVE` | — |
| DEF | — | `DEF: defend CAMP` | `DEF: 2 defend CAMP` |
| WARN | — | `WARN: enemies coming at RUINS` | `WARN: 3 enemies coming at RUINS`, **0** : `WARN: RUINS clear` |

Détails et sources : [docs/recherche-sombrelances.md](docs/recherche-sombrelances.md).

### Écran, couleurs et messages

La roue s'ouvre sous le curseur, puis chaque anneau sur la case choisie ; près d'un bord de l'écran, l'anneau (le premier aussi, depuis la 0.8.2) s'ouvre décalé juste assez pour rester entier. Si une case se retrouve alors sous le curseur, elle n'est prise qu'après un vrai mouvement. Chaque décalage est noté dans le rapport (`[fit ...]`, ou `norect` si le jeu ne donne pas la position des cases).

**Couleur = côté** : bleu = chez nous, rouge = chez eux. Jamais de mot à lire. Mid n'a pas de côté. Dans les messages (0.9.1), chez eux s'écrit comme les habitués, un E devant le lieu : `ERAMP`, `EFR`, `EROOF`, `ETUNNEL`, `EGY` ; chez nous reste `OUR RAMP`.

| Action | Relâcher après l'action | Étape 2 | Étapes optionnelles |
|---|---|---|---|
| EFC (leur porteur) | `EFC: attack their flag carrier` + ping | lieux en bleu, salle du drapeau comprise (0.9) : `EFC: their flag carrier is at OUR RAMP` | grosse case en haut = même lieu en rouge : `EFC: their flag carrier is at ERAMP` |
| FC (notre porteur) | `FC: escort our carrier` + ping | 3 cases (0.9.1) : **DEF** en haut (même call que le centre, puis les 6 lieux), **TAKE** en bas à droite (`TAKE: emergency, take their flag now`), **CAP** en bas à gauche (`CAP: emergency, our flag is home, cap now`), sans ping | après DEF, lieux en rouge, salle du drapeau comprise : `FC: escort our carrier, ETUNNEL` ; puis grosse case = même lieu en bleu : `FC: escort our carrier, OUR FLAG ROOM` |
| DEF | — | lieux en bleu : `DEF: defend OUR FLAG ROOM` | nombre : ALL (haut), 1, 2, 3, 5 : `DEF: 3 defend OUR FLAG ROOM` |
| ATTACK | `TAKE: emergency, take their flag now` (0.11.2), sans ping | lieux en rouge : `ATTACK: attack EROOF` | nombre : `ATTACK: everyone attack EROOF` |
| WARN (ex INC) | — | lieux en bleu : `WARN: enemies coming at OUR TUNNEL` | case du haut = même lieu en rouge (scouting), puis nombre ; ou nombre directement : `WARN: 3 enemies coming at OUR TUNNEL`. **0** en bas à gauche (0.9.1) = personne : `WARN: OUR RAMP clear`, `WARN: ERAMP clear` |

Relâcher au centre d'une étape optionnelle envoie ce qui est déjà choisi ; seul l'anneau rouge annule (les cases CANCEL ont disparu en 0.9). Notre porteur dans notre salle du drapeau : `FC > DEF > FR > FLIP` (0.9.1 : CAP a quitté la roue des lieux de FC). Format des messages : abréviation pro en tête, phrase simple pour les novices, côté et lieu en majuscules. Carte complète : [CommandAndConquer/Data.lua](CommandAndConquer/Data.lua) (la même source sert à l'add-on, aux tests et à la page d'entraînement).

Touches directes (Échap > Raccourcis > AddOns), par position depuis la 0.9 pour servir dans tous les BG : « C&C: 1 top » (EFC), « 2 top right » (ATTACK), « 3 bottom right » (FC), « 4 bottom left » (DEF), « 5 top left » (WARN) ouvrent directement l'étape 2 (pour FC, la roue DEF / TAKE / CAP). Les anciennes touches (« EFC only »…) n'existent plus : à refaire une fois.

### Mode expérimental

- **Pas d'anti-spam** (décidé le 22/11/2026) : chaque relâchement envoie son call. Il demandait un minuteur sécurisé, qui ne marche pas sur Forever.
- **Expérimental** (`/cnc exp on`, éteint par défaut, chaque nouveauté avec repli automatique) :
  - `hover` : une case n'est prise qu'après 0,1 s sur son icône (contre les faux calls en glissant trop vite) ;
  - `undo` : retaper la touche (sans rien choisir) dans les 3 s après un call envoie « Ignore my last call » ;
  - `carrier` : marque tête de mort sur leur porteur (`/cnc carrier enemy arena1`, `/cnc carrier friend arena2`) ; les pings n'en ont plus besoin depuis la 0.11.3 ; « I have their flag » automatique si tu portes. Attention : le code source Blizzard ne met pas `UnitIsUnit` dans l'environnement sécurisé, donc cette dernière partie ne marchera que si Forever l'ajoute (le rapport le dit).
- Les fonctions minutées (hover, undo) reposent sur `RegisterAutoHide` ; un auto-test au chargement vérifie qu'il marche, sinon elles restent coupées. Sur Forever il ne marche pas (`/cnc timers`, 22/11/2026 : jamais déclenché en 20 s, à l'écran comme hors écran), donc hover et undo restent coupés.
- **Rapport** : l'add-on note ce qui a marché ou bloqué (auto-test, calls envoyés, actions bloquées) dans ses SavedVariables, à la déconnexion ou au `/reload`. `CnC.cmd` le met sur le Bureau (voir « Débogage automatique »). `/cnc report` en affiche le résumé.

## Débogage automatique

Rien à cliquer, à taper ou à regarder en jeu : tout s'enregistre pendant que tu joues, puis **un double-clic et un fichier à envoyer**.

1. **Jouer.** L'add-on `CnCProbe` (silencieux, installé par `CnC.cmd`) garde en mémoire les 30 dernières secondes de la roue : souris, cases, résultat. Quand quelque chose cloche, il en garde un clip : call jamais revu dans le chat, deux calls différents en moins de 4 s, annulation après un choix, relâché sans rien envoyer, BG mal reconnu, roue décalée au bord, action bloquée, erreur Lua. Il répond aussi aux questions que seul le vrai jeu peut trancher (`probe/CnCProbe/Tests.lua`) : BG reconnu, pings acceptés, porteurs, état des bases, icônes, ce que Forever cache.
2. **Double-cliquer sur `CnC.cmd`.** Il crée `CommandAndConquer-rapport.txt` sur le Bureau, puis installe la dernière version.
3. **Envoyer ce fichier.** `lua5.1 tools/probe_report.lua rapport.txt --clips > docs/PROBE_RESULTS.md` donne les réponses et l'usage de la roue ; les clips vont dans `tools/clips/`, où `tools/probesim.lua` les rejoue dans le faux jeu à chaque push. Un bug vu en jeu devient ainsi un test.

La sonde n'envoie rien, n'affiche rien, et n'enregistre ni nom de joueur ni texte du chat. Elle est faite pour le développement : l'add-on marche sans elle.

Hors du jeu, `tools/clientcheck.lua` compare aussi tout ce que l'add-on utilise (fonctions, événements, icônes) à la description du client Forever publiée par Blizzard.

## Site

https://cnc.accura.dev, dans le dépôt [cnc-site](https://github.com/silentdany/cnc-site) : page d'accueil, bac à sable et terrain d'entraînement (Goulet, Arathi, îles Darkspear). **La roue du site, c'est la roue de l'add-on** : à chaque build, il télécharge les vrais fichiers Lua de l'add-on et l'émulation de l'API WoW des tests (`tools/sim/wowemu.lua`), et les exécute dans le navigateur avec [wasmoon](https://github.com/ceifa/wasmoon). Chaque push de l'add-on sur `main` relance ce build (`.github/workflows/site-deploy.yml`).

L'ancienne page (`web/`) a été retirée le 23/12/2026 ; elle reste dans l'historique git.

## Pourquoi « relâcher pour envoyer »

Testé en jeu le 17/11/2026 (Forever 1.60.1, build 70938) avec l'ancienne sonde manuelle (version 0.6, dans l'historique git) :

| Contexte | Hors BG | Dans le Goulet |
|---|---|---|
| `SendChatMessage` appelé par un add-on | OK | Bloqué (`ADDON_ACTION_BLOCKED`) |
| Bouton sécurisé qui lance une macro `/bg …` sur un clic ou une touche du joueur | OK | **OK** |
| Lecture du chat par un add-on | OK | Contenu caché (« secret ») |
| Macro `/ping [@cible]` lancée par le bouton sécurisé | — | **OK** |
| Position du joueur sur la carte (`C_Map`, `UnitPosition`) | — | Indisponible |
| Macro `/ping [@arena1]` ou `[@arena2]` (les porteurs, sans les cibler), vérifiée le 23/12/2026 (0.11.3) | — | **OK** |
| Ping de minicarte par un add-on (`Minimap:PingLocation`) | — | Bloqué (`ADDON_ACTION_BLOCKED`) |

La roue utilise donc un bouton sécurisé : tout le choix (action, lieu, nombre) se fait dans l'environnement sécurisé du jeu, et la macro part au relâchement de la touche, qui est une action du joueur.

## Installer

Copier le dossier `CommandAndConquer` dans `Interface/AddOns/` du client Forever.
Mises à jour (Windows) : double-cliquer sur [`CnC.cmd`](tools/CnC.cmd), posé n'importe où. Il trouve le jeu, met le rapport sur le Bureau, installe la dernière version (avec la sonde) et se met à jour lui-même. L'ancien `update-cnc.bat` le pose sur le Bureau et le lance.

Ensuite :

1. Échap > Raccourcis > AddOns : lier « C&C: wheel » à une touche (un bouton latéral de souris est idéal).
2. Automatique : en BG les calls partent en /bg ; ailleurs ils te sont chuchotés, pour t'entraîner.
3. `/cnc scale 1.3` : taille de la roue (0.6 à 2, défaut 1).
4. `/cnc ping` : pings avec les calls, oui ou non.
5. `/cnc status` : mode, taille, pings et touches liées.
6. `/cnc debug` : affiche dans le chat ce que la roue voit (diagnostic).

## Structure

| Dossier | Rôle |
|---|---|
| `CommandAndConquer/` | L'add-on |
| `probe/CnCProbe/` | La sonde : enregistreur silencieux de la roue (voir « Débogage automatique ») |
| `.github/workflows/test.yml` | Tests automatiques à chaque push : syntaxe Lua, fichiers des `.toc`, icônes, simulation de la roue |
| `tools/CnC.cmd` | Rapport et mise à jour en un double-clic (Windows). `tools/update-cnc.bat`, l'ancien, passe le relais. Testés sur un vrai Windows par `windows.yml` |
| `tools/probe_report.lua`, `tools/clips/` | Lit le rapport : réponses, usage, clips à rejouer |
| `tools/probesim.lua`, `tools/sim/replay.lua` | Test hors jeu de la sonde, et relecture des clips |
| `tools/clientcheck.lua`, `tools/client_api.lua`, `tools/data/` | L'add-on comparé à la description du client Forever |
| `tools/sim/wowemu.lua` | Émulation de l'API WoW (cadres, souris, raccourcis, code sécurisé, macros), partagée par les tests et le site |
| `tools/wheelsim.lua` | Test hors jeu de la roue : `lua5.1 tools/wheelsim.lua` (et `npm ci --prefix tools && node tools/websim-check.mjs` : le même test en Lua 5.4, moteur du site) |
| `tools/situations/` | Situations de jeu et le call attendu (Goulet, Arathi) : le test vérifie que chacune existe encore dans la roue |
| `.github/workflows/site-deploy.yml` | Relance le build du site à chaque push de l'add-on sur `main` |
| `tools/make_media.py` | Génère les textures de la roue (secteurs, centre, anneaux) |
| `docs/` | Carte v3 (historique ; la carte actuelle est Data.lua), recherche Arathi Basin et roue par BG (`recherche-arathi.md`), îles Darkspear et icônes du jeu (`recherche-sombrelances.md`) |

## Jalons

| Jalon | Statut |
|---|---|
| 1. Un add-on peut-il écrire en /bg sur Forever ? | Fait : non en direct, oui par bouton sécurisé |
| 2. Prototype de la roue (étapes 1 à 3) | v0.5 : 6 options par roue, SCOUT, EFC avec côté et escorteurs, étapes après la 2e optionnelles (clic droit abandonné : non fonctionnel sur Forever) |
| 3. Premier essai en BG réel | Fait (17/11) : les calls partent dans le canal Instance |
| 4. Refonte v0.8 (porteurs, pentagone, couleurs de côté) et page d'entraînement | Fait (20 au 22/11), testée en jeu |
| 5. v0.9 : anneau rouge d'annulation, WARN, salle du drapeau pour EFC, touches par position | Fait, testé en jeu (07/12) |
| 6. v0.10 : une roue par BG, Arathi Basin | Codé le 20/12 |
| 7. v0.11 : icônes du jeu sur toute la roue, îles Darkspear | Codé le 23/12, à tester en jeu |

## Licence

GPL-3.0 (`LICENSE`). Les icônes viennent du jeu et appartiennent à Blizzard Entertainment. Ce projet n'a aucun lien avec Blizzard Entertainment, ni avec Electronic Arts et ses jeux Command & Conquer. Publication sur CurseForge : [docs/CURSEFORGE.md](docs/CURSEFORGE.md).
