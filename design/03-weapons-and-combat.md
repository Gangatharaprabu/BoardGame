# 03 Weapons and Combat

## Weapon pads
- Each step tile has one **weapon pad** adjacent to it, outside the ring.
- A locked pad is shown as a marker with a **gold cost**. Spend gold to **unlock** and a weapon spawns there.
- Once a weapon has spawned, an **upgrade pad** appears adjacent to it (further from the ring), showing the **gold cost to upgrade**.
- OPEN: all 16 step tiles have a pad, or only some.

## Weapon data (each weapon)
- Name, element (Water, Air, Shock, or none), base damage, effect (single hit, area, slow, etc.).
- Unlock cost, upgrade levels with cost and stat gain per level.
- All values live in `/data/weapons.json`.

## Activation
- A weapon fires only when the hero **lands** on its tile (passing over does not fire it).
- It **auto-shoots** at the enemies. No aiming in the MVP (OPEN: target choice when several enemies).
- Between rolls the player can upgrade weapons before the next roll.

## Double activation
- If the hero lands on weapon tiles on **two rolls in a row**, a **double activation** triggers: a combined effect on the enemy plus a dedicated VFX.
- The combined effect depends on the **pair of weapons** (see combos).
- OPEN: also trigger when the two weapon tiles are adjacent, or any two consecutive landings; whether a third in a row stacks.

## Weapon combos
- Weapons can be used in combination. A combo table in `/data/weapons.json` maps pairs (by weapon or by element) to an effect.
- Placeholder idea: Water + Shock = a large damage burst; Air + Water = a slow; Air + Shock = chain hits. All OPEN.

## Damage to enemies
`damage = weapon damage x upgrade level multiplier x hero element bonus x combo multiplier`
Exact formula OPEN. The hero's attack stats and elemental gear can add to weapon damage (see `04-hero-and-gear.md`).

## Rule
**The only way to kill an enemy is a weapon activation.**
