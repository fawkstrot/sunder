# Sunder

Open `/sunder` or click the minimap emblem. Home opens chat rooms, favorites, search and the conversation log. Right-click the emblem for quick actions, Shift-click for Whispers or Ctrl-click for Guild Chat. Drag to reposition it. `/sun` works when another addon hasn't claimed it.

Sunder uses the game language for its settings, window menus, and feedback. Character names, chat titles you create, and profile names keep their original spelling. Type slash commands as shown, even when the surrounding help is translated.

## Find a setting

- **Home** shows your current profile. Open a room or search history, then use **Window settings** or **Chat appearance** for setup.
- **Chat** has seven pages in both hosts. Use **Windows** for size matching, **Appearance** for the live sample and styling, **Messages** for timestamps and phrase filters, and **Visibility** for dimming and motion. **Whispers**, **Guild** and **Party & Raid** cover room behavior. Try samples in **Help & about → Practice**.
- In **Appearance**, **Automatic** follows Ellesmere’s Forever look when available and uses Sunder neutral otherwise. The page also shows the current frame.
- To hide a phrase, open **Messages → More message options…** and turn on **Hide messages by phrase**. Enter one phrase per line. Active filters stay visible. Turning the filter off keeps the list for later.
- Open the three-line window menu for **Window settings**, **Arrange window** and the position lock. **Window settings** shows normal width and height. Choose **Match size…** on the window you want to change. Select a source, then copy once or enable **Keep matched**. A lock pauses matching. Matches with detached native slots last until docking, closing or ending the session.
- **Item Protection** locks individual physical copies. Remove protection before moving, equipping or using a copy. Check before selling, trading or destroying it. Those routes still require live verification.
- **Fishing**, **Nameplates**, **Auctions**, **Stun Meters** and **Whitelist** have their own pages. Whitelist permissions start off and apply to individual characters.
- **Profiles** starts with switching, creating and copying profiles. Paste a valid profile string to import a new one or replace the current profile. Open **Manage profiles** for delete and reset.
- **Help & about** has getting-started tips, command lists, practice, shortcuts and diagnostics. Review the local layout report before sharing it. Open `/sunder news` for version history.

You can reset Item Protection, Fishing or Auctions on its settings page. For Stun Meters, open **Tracking**. Expand **Reset options…**. Each confirmation explains what will change. Your protected items, fishing equipment sets and auction records stay intact.

## Chat shortcuts

| Command | Action |
| --- | --- |
| `/sunder messages` | Open [Whispers](WHISPERS.md). |
| `/sunder favorites` | Show favorite contacts in the people list. |
| `/sunder guild`, `/sunder party` | Open the Guild or Party/Raid room. |
| `/sunder search`, `/sunder history` | Search across sources or browse this character's conversation log. |
| `/sunder lock` | Start or finish editing the chat layout. Ellesmere Edit UI is optional. |
| `/sunder practice` | Start or end a local chat rehearsal. |

## Items and activities

| Command | Action |
| --- | --- |
| `/sunder items`, `/sunder protect` | Open Item Protection settings or toggle protection for the copy under the cursor. |
| `/sunder fish`, `/sunder fish options` | Toggle Fishing Mode or choose your key, gear and lure settings. |
| `/sunder nameplates` | Adjust friendly names, health bars and native settings. |
| `/sunder auctions`, `/sunder auctions options` | Open Auctions or change its settings. |
| `/sunder stuns` | Open Stun Meters settings. Add `preview` to see sample effects or `move` to position the stack. |

Open **Whitelist** in settings to grant invite and reset permissions separately. Use Tab to complete a full character name, then confirm it before granting access.

## Install or upgrade

Extract the Sunder folder into `Interface/AddOns`. Restart WoW to discover a new addon folder. Later Lua changes can use `/reload`. Sunder targets WoW Forever. Other clients still require testing.

When moving from ROTBOT Forever, use the manual upgrade ZIP once. It replaces the old executable addon with a data-only loader. Keep the loader enabled through the first Sunder login and a successful logout or reload. Sunder copies the old data once into SunderDB. Subsequent updates only require the Sunder folder. Avoid running two chat replacements together.

See [changes](CHANGELOG.md), [license](LICENSE) and [original Glassy/Glass credits](UPSTREAM_README.md). The bundled libraries retain their own notices.
