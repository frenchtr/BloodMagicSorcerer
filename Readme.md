# Blood Magic Sorcerer

A Baldur's Gate 3 sorcerer subclass. You pay hit points for Metamagic and spell slots, then spend later levels on Blood Arts, Blood Sense, Hemomancer, and Blood Mist.

This workspace is unpacked mod data. It has not been packed or tested in the game or Toolkit.

## Scope

- One subclass of vanilla Sorcerer, chosen at sorcerer level 1.
- Features through level 20. Levels 13-20 need a level-curve mod. These rows were written as subclass progressions, not against one named curve mod.
- Script Extender is required. Compatibility Framework and Community Library are required for subclass coexistence on PC.

## Features

| Level | Feature |
| --- | --- |
| 1 | Blood Magic, Blood Sacrifice |
| 3 | Blood Siphon, Blood for Sorcery |
| 6 | Two Blood Arts |
| 10 | Vampiric Touch; Blood Siphon cost for that spell is halved |
| 14 | One more Blood Art; Blood Sense |
| 18 | Hemomancer |
| 20 | Blood Mist |

Optional HP payments use toggles: Blood Magic, Blood Siphon, Blood Pulse, Blood Frenzy, and Hemomancer.

## Implementation notes

These points are BG3 or spec limits. The design was not rewritten to hide them.

- The spec does not name Blood Transfusion's hit point amount. The action uses sorcerer level and says so in the tooltip.
- The spec does not define "creature with blood." Blood Sense treats undead, constructs, elementals, oozes, plants, and ghosts as bloodless.
- Level 1 Blood Sacrifice says Hemomancer costs are halved below half HP. Blood Siphon is the level 3 HP-for-slot feature. The half-HP rule applies to those HP costs, and does not apply while Hemomancer empowerment is toggled, because level 18 says that hit point cost still cannot be reduced.
- BG3 cannot abort a spell after `UsingSpell`. If Blood Siphon cannot be paid, the slot is refunded and a notice is shown. The cast may already have resolved.
- Surprise cause is not always attributed to one creature. Blood Sense clears `SURPRISED` only when the cause has blood.
- Vanilla Flight uses an 18 m fly action. Blood Mist grants that Flight action and resist-all for 1 minute. A separate 9 m fly speed is not a vanilla movement mode.
- Blood Frenzy advantage on weapon attacks against the marked creature is applied as extra Charisma-modifier damage in script. A per-target Advantage boost is not a vanilla status field.
- Icons in this workspace are placeholder PNGs. Toolkit Convert UI Assets or an equivalent DDS pass is still required.
- `RequiredVersion` 29 is the sample value in the current Script Extender API docs. No extender was installed here to confirm the live version.
- Compatibility Framework and Community Library `Version64` values were copied from those projects' GitHub `meta.lsx` files, which may lag the Nexus paks.

## Requirements

Required on PC:

1. Baldur's Gate 3 Script Extender
2. Community Library
3. Compatibility Framework
4. A level-curve mod for levels 13-20

Optional:

- Other sorcerer subclass mods, if Compatibility Framework is installed

Not used:

- ImprovedUI
- Mod Fixer
- MCM
- 5e Spells

## Install

1. Pack this workspace with the Toolkit, LSLib, or Modders Multitool.
2. Convert localization XML to `.loca` if the packer does not do that.
3. Put the `.pak` in `%LOCALAPPDATA%/Larian Studios/Baldur's Gate 3/Mods`.
4. In BG3 Mod Manager, import the pak, enable it, and export the load order.
5. Load Community Library first, this mod next, and Compatibility Framework last.

Do not install mid-save without a backup. Respec after progression changes.

## Load order

1. Community Library
2. Level-curve mod, if used
3. Blood Magic Sorcerer
4. Compatibility Framework

## Changelog

- 1.0.0.0: First spec implementation. Placeholder icons. Script Extender mechanics. Levels 1-20.
