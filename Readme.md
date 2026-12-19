# Blood Magic Sorcerer

A Baldur's Gate 3 sorcerer subclass. You pay hit points for Metamagic and spell slots, then spend later levels on Blood Arts, Blood Sense, Hemomancer, and Blood Mist.

This workspace is unpacked mod data. It has not been tested in the game or Toolkit.

## Scope

- One subclass of vanilla Sorcerer, chosen at sorcerer level 1.
- Features through level 20. Levels 13-20 are written against Expansion. Subclass rows use this subclass `TableUUID`, `ProgressionType` 1, and the ClassDescription `Name`, which is how Expansion registers its own subclass progressions. Expansion owns the Sorcerer class 13-20 curve. This mod does not overwrite those class rows.
- Script Extender is required. Compatibility Framework inserts this subclass from `ParentGuid` on the Sorcerer ClassDescription. Community Library is required because Compatibility Framework requires it.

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
- Vanilla Gaseous Form blocks spellcasting with `BlockSpellCast()`. Blood Mist uses the Gaseous Form creature, template, and polymorph rules, and leaves that cast block off so the spec's "you can still cast" rule stays in the data. The mist creature's own spell list may still hide the sorcerer's spells. That was not tested in game.
- Blood Mist resists all damage, as the spec says. Vanilla Gaseous Form resists only nonmagical damage.
- Blood Frenzy advantage on weapon attacks against the marked creature is applied as extra Charisma-modifier damage in script. A per-target Advantage boost is not a vanilla status field.
- Icons in this workspace are placeholder PNGs. Toolkit Convert UI Assets or an equivalent DDS pass is still required.
- `RequiredVersion` 29 is the sample value in the current Script Extender API docs. No extender was installed here to confirm the live version.
- Compatibility Framework, Community Library, and Expansion `Version64` values were copied from those projects' GitHub `meta.lsx` files. Expansion's GitHub meta may lag the Nexus pak.
- `meta.lsx` now uses Patch 7 fields: `PublishHandle`, `guid` UUIDs, and dependency `ModuleShortDesc` entries. The subclass UUID and dependency identities are unchanged.

## Requirements

Required on PC:

1. Baldur's Gate 3 Script Extender
2. Community Library
3. Compatibility Framework
4. Expansion Level 13-20
5. Mod Configuration Menu, because Expansion requires it

Optional:

- Other sorcerer subclass mods, if Compatibility Framework is installed

Not used by this subclass itself:

- ImprovedUI
- Mod Fixer
- 5e Spells

MCM is required only because Expansion requires it.

## Install

1. Pack this workspace with the Toolkit, LSLib, or Modders Multitool.
2. Convert localization XML to `.loca` if the packer does not do that.
3. Put the `.pak` in `%LOCALAPPDATA%/Larian Studios/Baldur's Gate 3/Mods`.
4. In BG3 Mod Manager, import the pak, enable it, and export the load order.
5. Load Community Library and Expansion first, this mod next, and Compatibility Framework last.

Do not install mid-save without a backup. Respec after progression changes.

## Load order

1. Community Library
2. Mod Configuration Menu
3. Expansion
4. Blood Magic Sorcerer
5. Compatibility Framework

## Changelog

- 1.0.0.0: First spec implementation. Placeholder icons. Script Extender mechanics. Levels 1-20.
- Blood Mist now uses Gaseous Form. Subclass progressions are registered for Expansion and Compatibility Framework.
- `meta.lsx` updated for Patch 7 load-order fields. Packed LSF resources keep their region names.
