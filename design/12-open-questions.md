# 12 Open Questions

Highest priority first.

1. **Engine:** this is now a 3D game with animated hero, enemies and VFX. Recommended: Unity 6 (URP). Alternatives: Three.js or Babylon.js (TypeScript), or a pre-rendered isometric look in Phaser. Decision needed before any code.
2. **Board size:** the brief says both "8 tiles on each side" and "each side will have 4 tiles". Assumed 4 step tiles per side (20 tiles total).
3. **Round:** what counts as a round (one dice roll, or a full lap) for the round limit?
4. **Weapon pads:** one per step tile (16), or fewer?
5. **Double activation:** exactly when does it trigger (two landings in a row only, or also adjacency), and does it stack to three?
6. **Elements:** the matchup table between Water, Air and Shock, and what each gives (attack or defence).
7. **Enemy attack:** how many tiles per roll, how long hazards last, what "slow" does.
8. **Dice:** one or two, any way to influence the roll, unlimited rolls or limited?
9. **Gold:** do corners pay gold, is gold persistent across levels, is gear upgraded with gold?
10. **Targeting:** with several enemies, does a weapon pick randomly, nearest, or can the player choose?
11. **Failure:** what happens on a loss (retry, penalty)?
12. **Hero and story:** name, world, villain, narrator tone.
13. **Reference images:** add the board, hero, enemies, pad and upgrade-screen images to `design/refs/`.
14. **Working title.**
15. **Element list vs enemy art:** the enemy reference shows Fire, Water and a wind-and-lightning storm demon. Add Fire as a fourth element, and is the storm demon Air or Shock (or split into two enemies)?
