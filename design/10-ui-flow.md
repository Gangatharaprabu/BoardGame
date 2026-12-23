# 10 UI Flow (mobile, portrait)

## Screens (MVP)
1. **Board screen:** 3D board, hero, enemies in the middle, weapon and upgrade pads with costs, roll button, HUD (gold, hero life, round counter).
2. **Dice roll:** animated roll and result.
3. **Weapon fire / double activation:** camera and VFX moment.
4. **Enemy phase:** enemies throw elements, hazards appear on tiles.
5. **Hero upgrade screen:** hero with four gear slots, stats, upgrade buttons (mobile version of the reference).
6. **Narration cards:** level intro and outcome.
7. **Mini-game placeholder.**
8. **Win / lose screen.**

## Interaction notes
- Tapping a pad shows its cost and an unlock or upgrade button.
- Upgrades are available before each roll (not during the enemy phase).
- Camera should keep the whole board visible on a phone, and zoom briefly on key moments.

## Effects (prototype)
- **Enemy throws:** the enemy swells and glows, then lobs element-coloured balls in arcs. Each bursts on its tile and leaves a glowing marker (ambient particles per element: embers, droplets, sparks, wisps).
- **Hero lands on a hazard:** burst, ring, flash, floating "-N" or "SLOWED", camera shake on damage.
- **Hero lands on an unlocked weapon:** ring and column of light on the tile, the pad charges, a glowing shot with a particle trail arcs to the enemy, impact burst with damage number and "STRONG!" or "RESISTED".
- **Double activation:** banner with the combo name, bigger rings and beams, two shots (one per element), camera shake.
- **Enemy defeated:** large burst, ring, beam, then it shrinks away.
- All built from code in `src/ui/vfx.gd` (placeholder; real VFX art comes later).

## Board screen and menus (prototype, current)

- The game always opens on the board, ready to roll. Three currencies sit across the top: Gold, Scrolls and Sundust. Below them are the node name, the roll counter, and the hero and enemy life bars side by side.
- Bottom menu: Hero (left), a big dice-icon button (centre, rolls the dice; becomes a "back to board" button while a menu is open), Map (right).
- Hero menu: life and the four gear pieces; each upgrade costs gold plus one scroll. Stats and upgrades are not on the board.
- Map menu: three nodes in a chain. Tapping one shows its story and enemy. After winning a node the player chooses the next node from the map.
- The camera is isometric (orthographic) and follows the hero, but is held so the enemies in the middle never leave the screen.
- Only 8 step tiles, the ones next to the corners, have a weapon pad. A locked pad is a flat rectangle with a padlock and its price printed on it. An unlocked pad holds a 3D weapon (cannon, turbine, spear, brazier) with an idle animation, and a green plate above it shows the upgrade arrow and gold cost.
- A scroll sometimes appears on a step tile (30% per roll, never two at once). Landing on it collects it. Sundust is earned by defeating enemies; what it is spent on is still an open question.
