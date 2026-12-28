# Changelog

## 0.17.3 - 2026-12-29

- When another addon fades the button or the group sign out, Buff Bot now really hides it: the empty spot no longer catches clicks or shows tooltips

## 0.17.2 - 2026-12-28

- New: who in your party or raid needs a buff next. To the right of the button you see one name in class color and the icons of the missing buffs under it. Click an icon to cast it on that player, no need to change target. Buff them and the next name appears. Out of combat only.
- Paladins: it counts Kings, Might and Wisdom, single or Greater. One paladin in the group means one blessing per player, two mean two, three or more mean three. Kings comes first; Wisdom is not asked for warriors and rogues, Might is not asked for mages, priests, warlocks and hunters.
- Mages, priests and druids see the same for Arcane Intellect, Fortitude, Divine Spirit and Mark of the Wild.
- Fixed: the "Oath of Light is on no one" sign stayed off after a /reload or while someone in the group was far away.

## 0.15.2 - 2026-12-27

- Fixed: the red "Oath of Light is on no one" sign stayed hidden whenever any group member was out of sight, which in a ten-man dungeon is nearly always. Buff Bot now remembers who had your Oath last.
- Fixed: one member whose buffs can't be read no longer hides the group signs for everyone else.

## 0.15.1 - 2026-12-23

- First release on GitHub. Nothing changed in the addon itself

## 0.15.0 - 2026-12-23

- New key: Cast next buff (Esc > Options > Keybindings > AddOns). With nothing missing it does nothing

## 0.14.3 - 2026-12-23

- The single and the group version of a buff count as one, whoever cast it: with another mage's Arcane Brilliance on you, Arcane Intellect is no longer offered

## 0.14.2 - 2026-12-22

- The button leaves the screen in combat
