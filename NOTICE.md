# NOTICE

WarbandMate is an original community add-on suite for World of Warcraft Retail.

- The v2 rewrite was designed after studying the architecture and user-experience
  patterns of community add-ons such as **Enhance QoL** and **SKTools**. No source
  code, media assets, databases or data files from those projects are copied or
  redistributed here. Any interface or feature overlap is conceptual only.
- Legacy dungeon/raid route metadata in `addons/WarbandMate_Dungeon/Data.lua`
  and its Simplified Chinese translations in `DataZh.lua` (routes, map
  coordinates, boss order, notes, skip and achievement metadata) are adapted
  from **RetroRuns 3.7.1** by Chris Trost (Photek) with permission from the
  author. Those data files remain subject to the author's terms and are not
  relicensed under the MIT License.
- Special collection metadata in `addons/WarbandMate/Core/CollectionExtrasData.lua`
  (dragonriding manuscripts, soulshapes, Delver's Dirigible schematics, Pepe
  hats, druid form skins, warlock demon grimoires and hunter taming
  tomes/manuals: item/quest/artifact/appearance/spell IDs, source types,
  NPC/zone/rank metadata and names) is derived
  from **ManuscriptsJournal** by Teelo and its MIT-licensed Soulshapes Journal
  data component (Copyright (c) 2021 Christophe MICHEL) with permission from
  the author for this project. Only compact factual collection metadata is
  stored; the add-on uses its own UI code, localization structure and WoW
  client APIs. Those data rows remain subject to the source project's terms
  and are not relicensed under the MIT License.
- Map marker data in `addons/WarbandMate_MapNotes/Data.lua` is transformed from
  **HandyNotes: MapNotes 3.8.1** (author: BadBoyBarny) with permission from the
  author. The permission covers **data only, excluding icons**: this repository
  converts and redistributes static node metadata (coordinates, MapNotes node
  types, instance/zone IDs, layer and timeline flags) and uses World of Warcraft
  client built-in textures/icons for display. It does not copy or redistribute
  MapNotes BLP icon files, Lua UI code, Options, AceDB/AceLocale dependencies,
  MapGuessr or FogOfWar code. Those transformed data files remain subject to
  the source author's terms and are not relicensed under the MIT License.
  Rebuild with `lua tools/import_mapnotes.lua <HandyNotes_MapNotes dir> addons/WarbandMate_MapNotes/Data.lua`.
- World of Warcraft, Blizzard Entertainment and related names and assets are
  trademarks or registered trademarks of Blizzard Entertainment, Inc. WarbandMate
  is not affiliated with or endorsed by Blizzard Entertainment.
- The add-ons run locally inside the WoW UI sandbox. They do not bundle third-party
  libraries or make network requests; any optional third-party integration is
  provided by the APIs available in the game client.
- Lua code in this repository is licensed under the MIT License; see `LICENSE`.
