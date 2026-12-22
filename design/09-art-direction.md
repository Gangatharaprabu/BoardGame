# 09 Art Direction

## Style
- **3D**, stylized, bright, a **magical land**. All art follows one consistent style, as in the owner's reference images.
- The board is a 3D ring of tiles with the enemy arena in the middle.
- The reference images mentioned in the brief (board, weapon pads, upgrade pads, hero, enemies, hero upgrade screen) were **not received in text form**. Add them to `design/refs/` and link them here.

## Asset list (to be made or sourced)
- Board: corner tiles, step tiles, ring, centre arena, magical-land scenery
- Weapon pads (locked with coin cost), upgrade pads
- Weapons (per element, several upgrade looks)
- Hero (with swappable helmet, gloves, shoes, armor)
- Enemies (per type and element)
- Hazard VFX per element (Water, Air, Shock)
- Weapon fire VFX, hit VFX, double activation VFX per combo
- UI: HUD, gold counter, life bar, hero upgrade screen (mobile), narration cards
- Audio: dice, footsteps, coins, weapons, hits, ambience, music

## Sourcing approach
Stylized 3D packs (Synty, Kenney, Asset Store) plus AI 3D generation (Meshy, Tripo) for the unique pieces. Keep one style across everything, and render previews early to check consistency.

## Rule
Do not copy art, names or characters from other games.

## Reference notes: board (image 1, owner-supplied, not stored in this public repo)
Used for layout and mood only. Do not copy its names, art or characters.
- Camera: 3D, near top-down, whole board visible on a phone.
- Ring: square, 4 corners, roughly 6 to 7 tiles between corners per side (OPEN: confirm tile count, see 12-open-questions).
- Centre: flat open arena. Here it holds dice and a card deck; in our game it holds the enemies.
- Tiles: chunky, thick, edged in a contrasting colour, with small props on top.
- Surroundings: a soft, colourful themed ground with buildings and props around all four sides (ours: a magical land).
- Pads: round pads beside the tiles on the outer side, with props on them.
- Pad markers: floating bubble icons above each pad. Up-arrow = upgradeable, padlock = locked. Use the same idea for unlock and upgrade with coin cost.
- Labels: special tiles and corners carry a short text label.
- Mood: bright, saturated, toy-like, friendly.

## Reference notes: environment (image 2, owner-supplied, not stored in this public repo)
Used for the setting and mood. Do not copy it exactly.
- Setting: an ancient magical ruins clearing in a forest.
- Centre: a large circular carved stone platform with concentric rings, lit by a soft beam of light. Natural fit for the enemy arena.
- Around the centre: broken pillars, curved stone benches, crumbled arches and scattered ruins.
- Path: worn stepping stones leading in.
- Surroundings: lush grass with small white flowers, ferns, bushes, mossy boulders, tall trees at the edges.
- Light and colour: misty blue-green atmosphere with warm light on the focal point.
- Camera: elevated angle looking down at the centre.
- Style: semi-realistic painterly 3D.

## Style decision (OPEN)
Image 1 (board) is bright, saturated and toy-like. Image 2 (environment) is semi-realistic and misty.
Working proposal: board layout and pad markers from image 1, setting and mood from image 2, with stylized chunky materials so tiles, weapons, hero and enemies stay readable on a phone. Confirm with the owner.

## Reference notes: hero (image 3, owner-supplied, not stored in this public repo)
Used for the hero's look. Do not copy it exactly.
- Character: a young tribal warrior boy, stylized animated-film 3D, big head and small body, serious determined expression. Reads well at phone size.
- Face and hair: large brown eyes, messy dark-brown hair, a white mark on the forehead.
- Outfit: cream wrap with red-brown triangular tribal patterns, deep red sash, bead necklace with a bull-head pendant.
- Accessories: layered bronze bands on the upper arm, wrists and ankles. Barefoot.
- Weapon in hand: stone-tipped spear with wrapped binding.
- Palette: warm earth tones (sand, cream, terracotta, bronze) against a bright blue sky.

### Mapping to gear slots
| Slot | Base look | Upgrade / element idea |
|---|---|---|
| Armor | cream wrap and red sash | richer fabric, plates, element glow and patterns |
| Gloves | wrist and forearm bronze bands | bracers, gauntlets, elemental sparks |
| Shoes | ankle bands, bare feet | sandals, boots, element trail |
| Helmet | none (hair showing) | headband, crown, helmet, element aura |
Gear must be visible on the model, so the hero is built with swappable parts.

### Style note
Characters (hero, enemies) follow this stylized, warm, friendly look. See the style decision above.

## Reference notes: hero upgrade screen (image 4, owner-supplied, not stored in this public repo)
Used for layout and feel. Do not copy it exactly.
- Top bar: level badge with XP bar, energy, gold, gems, each with a "+" button, and a settings cog.
- Centre: the hero on a glowing stone pedestal, showing equipped gear (cape, sandals, bands), in a sunny ancient-city backdrop.
- Equipment slots: framed tiles around the hero, each with item icon, level ("Lv.N") and a green up-arrow when upgradeable. Tile colour shows rarity.
- Stats: plaques for ATK and HP under the hero.
- Buttons: "Change Hero", emblem badges.
- Lower panel: tabbed inventory grid ("By Quality", "My Collection", "Blacksmith").
- Bottom navigation: chest, Equipment (selected), map, upgrade, target.
- Frames and buttons: warm sandstone and gold, chunky, matching the hero's look.

### Adaptation for our game
- Only 4 slots (helmet, gloves, shoes, armor): bigger tiles, two on each side of the hero or one row below.
- Each tile shows an element icon (Water, Air, Shock) in addition to level and the upgrade arrow. Rarity colour is OPEN (could be dropped to keep element colour clear).
- Stat plaques: ATK, DEF, HP.
- Skip the collection grid in the MVP.
- The upgrade up-arrow marker matches the pad markers on the board, keeping one visual language.
- Fit for portrait phones.

## Reference notes: enemies (image 5, owner-supplied, not stored in this public repo)
Used for the enemies' look. Do not copy them exactly.
- Style: chibi demon warriors, big head and small body, strong silhouettes, same stylized look and warm ruins setting as the hero.
- Each enemy is identifiable by element through colour, effect and weapon:
  - Fire demon: dark body with glowing lava cracks, curved horns, flame hair, orange eyes, flaming staff, fire aura.
  - Water demon: teal skin, scale armour, spiked crown, cyan eyes, fangs, trident, water splash at the feet.
  - Storm demon: grey-purple skin, large dark wings, spiked crown and shoulder armour, yellow eyes, lightning on the arm, wind swirl at the feet. Could be Air or Shock.
- All wear tribal jewellery and gold-bronze armour pieces, so they feel part of the same world as the hero.

### Open item
The brief lists Water, Air and Shock, but this image shows Fire, and the storm demon mixes wind and lightning. See 12-open-questions.
