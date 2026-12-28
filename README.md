<p align="center">
  <img src="docs/logo.png" width="160" alt="Buff Bot logo" />
</p>

<h1 align="center">Buff Bot</h1>

<p align="center">One button that shows the buff you are missing. Click it and the buff is cast.</p>

<p align="center">
  <b>Stop checking your buff bar</b><br/>
  <b>Auras, blessings, flasks, elixirs, food, weapon oils, with a preset per spec</b>
</p>

## Get it

<p align="center">
  <a href="https://github.com/olegperegudov/wow-buffbot/releases/latest/download/BuffBot.zip"><img src="https://img.shields.io/badge/Download-BuffBot.zip-c8901a?style=for-the-badge" alt="Download BuffBot.zip" /></a>
</p>

1. **Unzip** it into `World of Warcraft/_forever_/Interface/AddOns/`. You should end up with `AddOns/BuffBot/BuffBot.toc`.
2. **Restart the game**, or type `/reload` if you are updating.
3. Look for the button on your screen. It shows up when you lack a buff; type `/buffbot` to choose which ones.

Or hand it to your AI agent: *"Install the WoW addon github.com/olegperegudov/wow-buffbot"*. Updating is the same request again. Every version is on the [releases page](https://github.com/olegperegudov/wow-buffbot/releases).

## It does not work in combat or in battlegrounds

Blizzard hides buffs from addons there, so no addon can tell what you are missing. Buff Bot does not guess:

- **In combat** the button is hidden and comes back after the fight.
- **In battlegrounds** it stays quiet about buffs, out of combat too. Arenas are most likely the same (not tested).
- **In the open world** the game sometimes hides a buff as well. Buff Bot then skips it instead of asking for something you may already have.

Buff up before the pull and before you enter a battleground.

## Tested mostly on a paladin

I play a paladin, and that is where Buff Bot got nearly all of its testing. Other classes have their buffs in it, but they have been tried far less. If something is off or missing on yours, [tell me](https://github.com/olegperegudov/wow-buffbot/issues/new/choose): your class and the buff are enough.

## One preset for every way you play

Tank, healing, PvP, solo. Put spells and items into groups; the button offers the first missing one, from top to bottom. It remembers your last preset for each spec.

![The preset editor](docs/screenshots/presets.jpg)

- **Class buffs** for every class, cast at your highest learned rank.
- **Items from your bags**: flasks, elixirs, potions, scrolls, food, weapon oils and stones.
- **Find Minerals, Find Herbs** and the like.
- **Remove**: buffs you do not want, such as Blessing of Salvation on a tank, are cancelled with the same button.

## Who in your group needs a buff

In a party or raid, a "!" to the right of the button shows one player who lacks your buff: the name in class color, the missing buffs as icons under it. Click an icon to cast it on that player, without changing your target. Then the next name appears.

- **Paladins**: Kings, Might and Wisdom, single or Greater. Two paladins in the group means two blessings on everyone, three or more means three. Kings comes first, and nobody is offered a blessing their class has no use for.
- **Mages, priests, druids**: Arcane Intellect, Fortitude, Divine Spirit, Mark of the Wild.
- **Oath of Light**: a separate sign lights up when nobody in the group has it.

## A key, if you prefer

Esc > Options > Keybindings > AddOns > **Cast next buff**. One press casts one buff. With nothing missing it does nothing.

Click the preset name above the button to switch presets, right-click it to open the editor, drag it to move the button. Size and language are in Settings.

![Settings](docs/screenshots/settings.jpg)

## Good to know

- One click casts one buff. The game does not let addons cast on their own.
- The party sign shows one player at a time and works out of combat only. Players too far away to read are skipped.
- Paladins: it recognizes Greater Blessings but offers only the single ones. Seals are not covered.
- Shaman weapon enchants are not covered.
- Oils and sharpening stones go on the main hand only. Rogue poisons work on both hands.

## Something wrong, or missing?

[Open an issue](https://github.com/olegperegudov/wow-buffbot/issues/new/choose). A screenshot and one line on what you expected are plenty. Issues are read, and they decide what comes next.

## More

What changed: [CHANGELOG.md](CHANGELOG.md). Made for WoW Forever, free, MIT license.

<sub>World of Warcraft is a trademark of Blizzard Entertainment. This is a fan-made addon, not affiliated with Blizzard.</sub>
