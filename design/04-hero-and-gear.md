# 04 Hero and Gear

## Hero
- The player plays with **one hero**. (OPEN: can the player choose between several heroes later.)
- The hero has **life**. Life goes up as gear is upgraded.
- Reference image of the hero goes in `design/refs/`.

## Gear slots
| Slot | Notes |
|---|---|
| Helmet | |
| Gloves | |
| Shoes | |
| Armor | |

Each piece has:
- **Attack** and **defence** stats
- **Element type**: Water, Air or Shock. This list will grow, so the data must not hard-code three types.
- **Life bonus**
- **Upgrade levels** with a gold cost per level (OPEN: gold or another currency)

## Element effects
Depending on the elements of the gear the hero wears, the hero gets either **defence** or **attack power** against enemies and hazards of a particular element.
- Placeholder rule: gear of element E gives defence against hazards of element E, and attack bonus against enemies weak to E.
- OPEN: the matchup table (what is strong against what). It is data, in `/data/elements.json`.
- OPEN: set bonuses for wearing several pieces of the same element.

## Upgrade screen
- A mobile-fit version of the reference upgrade screen: hero in the middle, four gear slots, stats and upgrade buttons. Reference image to be added.

## Life
`max life = base life + sum of gear life bonuses`. Hazards and enemy attacks reduce it. Life is restored between levels (OPEN: or by items).
