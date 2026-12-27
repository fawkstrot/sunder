local Core = unpack(select(2, ...))
Core.NewsEntries = {{name = "0.2.1 (2026-11-09)", items = {[[
- Messages now stays open by default, including when empty. The new keep-open setting is under Window & visibility.
- With keep-open disabled, manually opening Messages starts a fresh inactivity timer.
- New Preview & testing page: seeded dummy conversations, unread badges and test notifications.
- The first sample conversations stayed local and could not be replied to or detached.
- Real conversation activity ends preview automatically; test sounds do not delay real notification sounds.
]]}},{name = "0.2.0 (2026-11-09)", items = {[[
- New Whispers settings: main-dock conversation tabs or a separate Messages window.
- Unified movers/resizing, unread badges, pins, reply/detach/search/copy actions.
- Custom chimes, SharedMedia sounds, preview, throttling and DND/combat muting.
- Inactivity fading, typing/unread protection and independent timestamps.
- The first version saved recent character whispers with original timestamps. Battle.net history arrived later.
- /sunder whispers opens settings; /sunder messages or Shift-clicking the minimap emblem opens Messages.
]]}},{name = "0.1.1 (2026-11-09)", items = {[[
- Editors appear only while typing and fade away when finished.
- Chat smoothly reclaims the editor space while retaining per-window input routing.
]]}},{name = "0.1.0 (2026-11-09)", items = {[[
Sunder: first release

- Chat foundation based on Glassy 1.9.7.
- Unified lock, move and resize controls for main and detached windows.
- Per-window chat editors and corrected edit-mode outlines.
- Minimap launcher and modular Home / Chat configuration.
- Optional native EllesmereUI settings, window skins and fonts.
- Independent saved settings, copied once from Glassy when available.
]]}}}

table.insert(Core.NewsEntries,1,{name="Sunder 0.9.11 (2026-11-11)",items={[[
- Introducing Sunder: modular messaging and quality-of-life tools.
- New fractured-stone emblem for the minimap, addon list and settings.
- /sunder opens settings; previous commands and existing item-lock bindings remain compatible.
- Existing profiles, messages, favorites, item protection and window layouts migrate once through the data-only legacy loader.
- Development now lives in its own Git repository with checked deployment and release packaging.
]]}})


table.insert(Core.NewsEntries,1,{name="Sunder 0.10.0-alpha.1 (2026-11-16)",items={[[
- Alpha preview: dedicated Guild and Party/Raid rooms with shared controls and compact member lists.
- Durable Whispers conversations and a Previous groups browser for saved group logs.
- Shared favorites, pins, class/level details, dim timestamps and compact message labels.
- Unified dragging, locking, resizing, collapse, surfaces and scroll indicators.
- Strict item protection remains; experimental protection controls have been removed.
- WoW Forever 1.60.1 only. Back up account data; some native behaviors still need live validation.
]]}})

table.insert(Core.NewsEntries,1,{name="Sunder 0.10.0-alpha.2 (2026-11-16)",items={[[
- Collapse General or a room in either direction. A single restore arrow points back the way it opens.
- Header controls share an order. General's lock protects its position and size.
- Improved transcript wrapping, restored sidebar backgrounds and clicks between adjacent chat windows.
- Try /sunder practice for timed sample conversations and groups. Pause or step through them without using real chat.
]]}})

table.insert(Core.NewsEntries,1,{name="Sunder 0.10.0-alpha.3 (2026-11-18)",items={[[
- Fixed Combat Log grip input and improved message flow, shared window bounds and scrolling.
- Review searchable saved conversations with day and pause dividers. Combat events remain session-only.
- Minimize Whispers, Guild or Party into tabs above General; notifications follow the minimized Whispers host.
- Explore the redesigned Guild dashboard and group archives with class colors and roster changes.
- Conversation storage offers a review near 4 MiB instead of automatically deleting history.
- WoW Forever 1.60.1 alpha. Legacy records may lack dates or character details.
]]}})

table.insert(Core.NewsEntries,1,{name="Sunder 0.10.0-alpha.4 (2026-11-19)",items={[[
Fixed repeated keyboard errors and a reload-time room history error. Improved Combat Log resizing, window minimums and compact minimized tabs.
]],[[
Added optional Fishing Mode and equipment-set macro, cascading font and bubble controls, and opt-in native friendly nameplate settings. See the feature guides for setup and current alpha verification limits.
]]}})

table.insert(Core.NewsEntries, 1, {name = "Sunder 0.10.0-alpha.5 (2026-12-22)", items = {[[
- Open /sunder for one settings window and shortcuts to chat, search and history. Ellesmere Quick access opens the same window.
- Use Match size in Chat > Windows to copy or follow a window’s live dimensions. Drag a people list divider to resize it, or double-click to reset.
- Titles and member names follow chat text. Customize them in Chat > Appearance. Use /sunder opacity to adjust combat and idle dimming.
- Raid Chat marks subgroup messages with [Party]. Sending with /party still reaches only your subgroup.
- Search live and saved messages with /sunder search. Sort Whispers by name, unread count or activity. Battle.net replies keep the account target.
]],[[
- Whitelist has separate permissions for invites, invite suggestions and Sunder Reset. Each starts off. Reset advice arrives in party chat before logout.
- Adjust group health bars in Nameplates. New profiles start with party and raid bars where WoW allows them.
- Compare faction auction listings with /sunder auctions. Try optional crowd control timers with /sunder stuns preview.
- Let the Fishing Mode key apply a missing lure with /sunder fish lure on. Check Item Protection for saved locks that need attention.
]]}})

table.insert(Core.NewsEntries, 1, {name = "Sunder 0.10.0-alpha.6 (2026-12-22)", items = {[[
- Gold unread counts pulse twice on new messages. For a steady glow, open /sunder opacity and set Motion to Reduced or Off.
- Jump to latest counts new messages while you read back. Dates stay clear of the text as you scroll.
- Click a whisper notification to find that message. Normal motion briefly marks the line in amber. Page through extra notifications when space is tight.
]], [[
- Room titles now line up with General. The zero hides when you’re caught up. Click the bubbles to expand a collapsed room or open the Whispers picker and see unread counts.
- Pins and stars light up on hover. Appearance previews the title icon and underline. Hover over a disabled Home shortcut to see why it’s unavailable.
]]}})

table.insert(Core.NewsEntries, 1, {name = "Sunder 0.10.0-alpha.7 (2026-12-24)", items = {[[
- Open /sunder trade to browse offers. Repeats stay in place. Compare linked items or star one to watch for new offers.
- Guild keeps Chat, Overview, Members and Activity together. Filter the charts by class and location, or check Activity for online favorites and roster changes.
- Minimize rooms beside General. Choose More to see tabs that don’t fit, or use Pop out room to restore a separate window.
]], [[
- Guild restores its roster on reload even when Forever returns a blank realm name. The Party icon appears before you open the room.
- Unread names and counts pulse together until read. Choose First new to resume reading or Jump to latest to catch up.
- Use Show context in search. Click a web or Discord link in chat to select the address for Ctrl+C.
]]}})

table.insert(Core.NewsEntries, 1, {name = "Sunder 0.10.0-alpha.8 (2026-12-25)", items = {[[
- Trade pulses for new offers and changed terms while you read another tab. Reposts and chatter stay quiet.
- Open /sunder trade to move verified regional Trade posts out of General. Close Trade to see new posts in General again.
- Tabs fit more snugly. The three dots show how many are hidden. Open the menu for each tab's unread count.
]], [[
- Party and Trade now show their icons before you hover. Clickable labels brighten without changing size.
- Guild Chat keeps recent messages across loading screens. The guild name is larger, and chart labels light up on hover.
- Large chat logs offer Review history in chat. You can also open /sunder history at any time.
]]}})

table.insert(Core.NewsEntries, 1, {name = "Sunder 0.10.0-alpha.10 (2026-12-26)", items = {[[
- Select Chat in Guild and press Enter to type. Use /g, /party or /raid followed by a space to switch rooms. In a raid, /party still reaches only your subgroup.
- /w opens Whispers when WoW confirms the name. /say, /yell and numbered channels take you to General.
- Click a Trade offer to start a private reply in Whispers. The shop icon hides or restores the offer. Click a seller’s post count to see their other listings.
- Selling and Buying recognize more ads. New offers keep their gold edge for 30 seconds.
]], [[
- Drag a tab onto another floating chat header to share the window. The minus returns the whole group to General.
- The bubbles count unread messages in hidden rooms. General’s own count comes after its name.
- Chat uses WoW’s own cursor. Links light up behind the text on hover. Search fields share a subtle background.
- In Guild Overview, switch between Classes, Levels and Ranks. Open Favorites beside the chart to see who’s online.
]]}})

table.insert(Core.NewsEntries, 1, {name = "Sunder 0.10.0-alpha.11 (2026-12-27)", items = {[[
- Select Trade outside combat and press Enter to write below the offers. Check the channel number before sending. Click an offer for a private reply.
- If the channel changes while you type, press Enter again to review the draft and destination.
- Unread titles brighten together every 2.4 seconds. Choose Reduced or Off in Chat > Visibility for a steady glow.
]], [[
- Chat tabs share even spacing. Narrow lists stack the star and pin to leave more room for names.
- Whispers keeps the recipient beside your draft when two names start alike. New arrivals keep the current preview readable.
- Turn pages in Previous groups beside Back to live chat. Linked windows follow changes as you group and separate tabs.
]]}})
