# CurseForge

What to paste on the page of the project, and how a version goes out.

## The project

| Field | Value |
| --- | --- |
| Game | World of Warcraft, add-ons |
| Name | Command & Conquer |
| Summary | Battleground calls in one gesture for WoW: Forever: hold a key, flick, release, and your call is in /bg. |
| Main category | PvP |
| Other category | Chat & Communication |
| License | GNU General Public License version 3 (GPLv3) |
| Logo | `docs/curseforge/logo.png`, 400 x 400, drawn by `tools/logo.py` |
| Source | https://github.com/silentdany/command-and-conquer |
| Issues | https://github.com/silentdany/command-and-conquer/issues |

**The name.** Command & Conquer is a trademark of Electronic Arts, whose modding guidelines forbid using it to promote a mod. Dany keeps it, knowing that CurseForge may refuse the page or take it down (27 Dec 2026). Never use a logo, a font or a picture of those games, and keep the notice at the end of the description.

The pictures of the gallery are taken in the sandbox of the website, which runs the add-on's own files, and the description says so. They hold icons of the game, so they are not kept here.

## A version

1. The same version in `CommandAndConquer/CommandAndConquer.toc`, `CommandAndConquer/Data.lua` and at the top of `CHANGELOG.md`, written for players.
2. A tag `v` and the version, on `main`. `.github/workflows/release.yml` checks all of it, then publishes on CurseForge and on GitHub.

`.github/workflows/package.yml` builds the same zip at each change, without publishing.

The first one also needs the number of the project (`## X-Curse-Project-ID` in the TOC) and its key (the secret `CF_API_KEY` of the repository). Without them, nothing goes out.

## The description

CurseForge wants English first.

---

**Your battleground calls, in one gesture.**

Hold a key, flick toward an action, then a place, and release. Your call is in `/bg`, written in full, without leaving the fight or touching the chat.

For **World of Warcraft: Forever** only (client 1.60.1).

## How it works

1. **Hold** your key: the wheel opens under your cursor.
2. **Flick** to one of five actions, then to a place, then to a number if you want one.
3. **Release**: it is sent. `WARN: 3 enemies coming at BLACKSMITH`.

Changed your mind? Release in the red ring around the wheel, and nothing goes out.

## Three battlegrounds, three wheels

- **Warsong Gulch**: their carrier, ours, attack, defend, warn, with six places on each side. Blue is our side, red is theirs.
- **Arathi Basin**: retake, attack, help, defend, warn, with the five bases where they stand on your map.
- **Darkspear Islands**: the same actions as Warsong Gulch, with the four bases and the flag in the middle.

The add-on picks the right wheel when you enter. Anywhere else, the calls are whispered to you alone, so you can practice.

## Good to know

- It works in combat, even while you carry the flag.
- Your team does not need the add-on: the calls are plain `/bg` messages, in English.
- It sends nothing on its own. Only your key does, when you release it.
- Calls about a flag carrier also ping him, or your target when the game does not show him. `/cnc ping` turns the pings off.
- The Warsong Gulch wheel has been used in real games. The two others are newer: if something looks wrong there, tell us.

## Set it up

1. Esc, Key Bindings, AddOns: bind **C&C: wheel** to a key. A side button of the mouse is ideal.
2. Hold it in a city to try it.

You can also bind one key per action. Commands:

- `/cnc` the help
- `/cnc status` the version, the size, the pings and your keys
- `/cnc scale 1.3` the size of the wheel, from 0.6 to 2
- `/cnc ping` the pings, on or off
- `/cnc map wsg`, `ab` or `di` the wheel to practice with

## Try it before you install it

The same wheel runs in your browser on [its website](https://cnc.accura.dev/en), with a [training ground](https://cnc.accura.dev/en/training-ground).

## Credits

Free, under the GPL-3.0 licence. The icons of the wheel are the game's own, read from your client.

The pictures are taken on our website, where the add-on's own code runs outside the game.

World of Warcraft is a trademark of Blizzard Entertainment, Inc. Command & Conquer is a trademark of Electronic Arts Inc. This add-on has nothing to do with the strategy games of that name, and is not affiliated with or endorsed by Blizzard Entertainment or Electronic Arts.

---

## En français

**Vos calls de champ de bataille, en un geste.**

Tenez une touche, glissez vers une action, puis un lieu, et relâchez : le call part dans `/bg`, en toutes lettres, sans quitter le combat.

- **Goulet des Chanteguerres, bassin d'Arathi, îles des Sombrelances** : chacun sa roue, choisie toute seule en entrant.
- **Votre équipe n'a besoin de rien** : les calls sont de simples messages, écrits en anglais.
- **Un anneau rouge pour annuler**, à tout moment.
- **Pour s'entraîner**, les calls vous sont chuchotés hors des champs de bataille.

Pour commencer : Échap, Raccourcis, AddOns, puis liez « C&C: wheel » à une touche. La même roue s'essaie [sur le site](https://cnc.accura.dev/fr).

Pour World of Warcraft: Forever uniquement. Gratuit. Aucun lien avec les jeux Command & Conquer d'Electronic Arts.
