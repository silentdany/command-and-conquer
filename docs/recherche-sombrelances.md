# Darkspear Islands (îles des Sombrelances) : recherche et roue

Note du 23/12/2026. Roue codée en 0.11, à tester en jeu.
Deux sortes de sources : les fichiers du client Forever (build 1.60.1.71619, tables lues sur [wago.tools](https://wago.tools)) et des guides, dont l'annonce de Blizzard. Ce qui n'est pas sûr est marqué **à vérifier**.

## 1. Le BG

| Point | Ce qu'on sait | Source |
|---|---|---|
| Taille, niveaux | 15 contre 15, niveaux 30 à 60 | client (`BattlemasterList`), Blizzard |
| Victoire | Premier à 2000 points (des guides de la bêta disaient 1500) | Blizzard |
| Objectif | 4 bases à tenir, et un drapeau neutre au centre à rapporter dans une base que ton équipe tient. Plus tu tiens de bases, plus le drapeau rapporte | Blizzard, guides |
| Porteur | Ralenti (85 % de la vitesse, **à vérifier**) | overgear |
| Terrain | Deux îles et des ponts ; l'eau tue (requin) | Blizzard, guides |
| Départs | Alliance sur l'île verte au nord, Horde sur l'île orange au sud | carte du jeu |
| ID | Map **2997**, UiMap 2524, « Darkspear Islands » / « Îles des Sombrelances » | client (`Map`, `UiMap`) |

### Géographie (nord en haut, positions exactes de `AreaPOI`)

```
   COVE (NO)  Shipwreck Cove          TOWER (NE)  Abandoned Tower
                     drapeau (centre)
   CAMP (SO)  Camp                    RUINS (SE)  Ruins
```

## 2. La roue (0.11)

Des porteurs comme au Goulet, des bases comme en Arathi. L'étape 1 est donc **exactement celle du Goulet** (mêmes cases, mêmes touches directes) ; l'étape 2 est un pentagone comme en Arathi, avec le drapeau (MID) en haut et les 4 bases à leur place sur la carte.

| Action | Relâcher après l'action | Avec un lieu | Avec un nombre |
|---|---|---|---|
| EFC | `EFC: attack their flag carrier` + ping | `EFC: their flag carrier is at RUINS` + ping | — |
| ATTACK | — | `ATTACK: go take ABANDONED TOWER` | `ATTACK: everyone go take MID` |
| FC > DEF | `FC: escort our carrier` + ping | `FC: escort our carrier, CAMP` + ping | — |
| FC > TAKE | `TAKE: the flag is free, take it now` | — | — |
| FC > CAP | `CAP: bring the flag to one of our bases` | `CAP: bring the flag to SHIPWRECK COVE` (pas de MID : il n'y a pas de base au centre) | — |
| DEF | — | `DEF: defend CAMP` | `DEF: 2 defend CAMP` |
| WARN | — | `WARN: enemies coming at RUINS` | `WARN: 3 enemies coming at RUINS`, **0** : `WARN: RUINS clear` |

Choix faits, à confirmer par Dany après quelques parties :

1. **Pas de RETAKE ni de HELP** : la 1re étape n'a que 5 cases, et garder celle du Goulet évite d'apprendre une troisième roue. « Ils prennent la base » se dit `WARN`, « venez m'aider » se dit `DEF` ou `WARN` avec un nombre.
2. **Pas de couleur de côté** : comme en Arathi, une base change de main pendant la partie.
3. **Libellés courts** : MID, TOWER, RUINS, CAMP, COVE. Les messages donnent le nom entier, comme il est affiché par le jeu en anglais.

## 3. Icônes du jeu

`Interface\Minimap\POIIcons` : 14 icônes par ligne, 16 px, une tous les 18 px. Le site les montre sur la carte de l'entraînement. La roue les a eues un temps ; depuis, elle a les icônes de sorts et de hauts faits du jeu (`ns.ICONS` dans `Data.lua`, choix de Dany du 23/12/2026), plus nettes et du même style que les actions.

| Base | Neutre | Alliance | Horde | Alliance en train de prendre | Horde en train de prendre |
|---|---|---|---|---|---|
| Arathi : Gold Mine | 16 | 18 | 20 | 17 | 19 |
| Arathi : Lumber Mill | 21 | 23 | 25 | 22 | 24 |
| Arathi : Blacksmith | 26 | 28 | 30 | 27 | 29 |
| Arathi : Farm | 31 | 33 | 35 | 32 | 34 |
| Arathi : Stables | 36 | 38 | 40 | 37 | 39 |
| Camp (DI) | 31 | 33 | 35 | 32 | 34 |
| Shipwreck Cove (DI) | 145 | 146 | 148 | 147 | 149 |
| Abandoned Tower (DI) | 150 | 151 | 153 | 152 | 154 |
| Ruins (DI) | 217 | 215 | 216 | 218 | 219 |
| Drapeau (DI) | 45 | 43 | 44 | — | — |

La roue ne montre pas qui tient la base. Idée pour plus tard : colorer l'anneau de l'icône en direct (`C_AreaPoiInfo.GetAreaPOIInfo` donne ce numéro), si Forever laisse les add-ons le lire en BG (**à tester avec la sonde**).

## 4. Autres BG du client

La liste des cartes de Forever contient aussi l'Alterac (30) et la Bataille de Gilnéas (3005). Pas de roue pour eux : l'add-on les reconnaît et chuchote les calls au lieu de les envoyer en /bg. Même chose pour tout BG dont il ne connaît pas l'ID.

## Sources

- [Battle for the Darkspear Islands in World of Warcraft: Forever (Blizzard)](https://worldofwarcraft.blizzard.com/en-us/news/24307308/battle-for-the-darkspear-islands-in-world-of-warcraft-forever)
- [Darkspear Islands guide (Overgear)](https://overgear.com/guides/wow-forever/darkspear-islands/)
- [WoW Forever Darkspear Islands battleground (Conquest Capped)](https://conquestcapped.com/guides/wow-forever/wow-forever-darkspear-islands-battleground/)
- [Template:Darkspear Islands (Warcraft Wiki)](https://warcraft.wiki.gg/wiki/Template:Darkspear_Islands)
- Tables `Map`, `AreaPOI`, `AreaPOIState`, `BattlemasterList`, `UiMapAssignment` du client Forever, [wago.tools](https://wago.tools/db2/AreaPOI?build=1.60.1.71619)
