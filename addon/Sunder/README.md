# Sunder

Open `/sunder` or click the minimap emblem. Home opens chat rooms, favorites, search and the conversation log. Right-click the emblem for quick actions, Shift-click for Whispers or Ctrl-click for Guild Chat. Drag to reposition it. `/sun` works when another addon hasn't claimed it.

Sunder uses the game language for its settings, window menus, and feedback. Character names, chat titles you create, and profile names keep their original spelling. Type Sunder commands as shown, even when the surrounding help is translated. WoW recognizes its usual channel aliases.

See [what’s new in 0.10.0-alpha.10](LATEST.md) for WoW Forever 1.60.1.

## Find a setting

In Ellesmere, choose **Sunder → Settings → Quick access → Open Sunder settings**. Ellesmere closes and the same Sunder window opens. Use `/sunder` to go straight there. Ellesmere Edit UI, fonts and the optional skin still work.

- **Home** shows your current profile. Open a room or search history, then use **Window settings** or **Chat appearance** for setup.
- **Chat** has eight pages. Use **Windows** for size matching, **Appearance** for the live sample and styling, **Messages** for timestamps and phrase filters, and **Visibility** for dimming and motion. **Whispers**, **Guild**, **Party & Raid** and **Trade** cover room behavior. Try samples in **Help & about → Practice**.
- In **Appearance**, **Automatic** follows Ellesmere’s Forever look when available and uses Sunder neutral otherwise. The page also shows the current frame.
- To hide a phrase, open **Messages → Phrase filters and recent messages…** and turn on **Hide messages by phrase**. Enter one phrase per line. Active filters stay visible. Turning the filter off keeps the list for later.
- Open the three-line window menu for **Window settings**, **Arrange window** and the position lock. **Window settings** shows normal width and height. Choose **Match size…** on the window you want to change. Select a source and the dimensions to copy. Choose **Copy once** or turn on sync and use **Link width**, **Link height** or **Link size**. A lock pauses matching. Matches with detached native slots last until docking, closing or ending the session.
- **Item Protection** locks individual physical copies. Remove protection before moving, equipping or using a copy. Check before selling, trading or destroying it. Those routes still require live verification.
- **Fishing**, **Nameplates**, **Auctions**, **Stun Meters** and **Whitelist** have their own pages. Whitelist permissions start off and apply to individual characters.
- **Profiles** starts with switching, creating and copying profiles. Paste the string and click **Accept**. Enter a unique name and press Enter for **Import as new**, or choose **Replace current** and confirm. If you edit the string or switch profiles, accept the string again. Open **Manage profiles** for delete and reset.
- **Help & about** has getting-started tips, command lists, practice, shortcuts and diagnostics. Review the local layout report before sharing it. Open `/sunder news` for version history.

You can reset Item Protection, Fishing or Auctions on its settings page. For Stun Meters, open **Tracking**. Expand **Reset options…**. Each confirmation explains what will change. Your protected items, fishing equipment sets and auction records stay intact.

## Chat shortcuts

Select a conversation, the **Chat** tab in Guild or the live group transcript and press Enter. The field uses WoW’s cursor. When the room clearly identifies the audience, you can start typing at the left edge. General and replies to a different audience keep a destination label.

Press **/** to start a command in General. An existing General draft resumes first. Outside combat, type a channel command followed by a space to bring up the matching room.

- `/g` opens Guild Chat. `/party` and `/raid` open your live group chat. In a raid, look for the Party label when writing only to your subgroup.
- `/w` opens Whispers once WoW resolves the full character name.
- `/say`, `/yell` and joined channels such as `/2` use General.

If another field has focus or a different draft is waiting, check the recipient before sending. Incoming messages and restored windows leave your typing alone.

Drag a live room tab, a floating title or a secondary WoW tab onto a floating header. Drop at the gold line to share the window. Drag a tab out to separate it. Drag the blank header to move everything together. The minus returns the whole set to General and clears the grouping. You can then pop out just one room. General stays in the main window.

Use the up or down chevron to collapse toward that edge. The remaining arrow expands the window. Choose **Minimize to General** or drag a room title onto General’s header. Click the room name to read it there, or choose **Pop out room** to float it again. The three-dot menu shows how many tabs don’t fit and lists them with their unread counts. Click the bubbles beside General for the next unread room or right-click for the room list. The bubbles beside **Whispers** open the conversation picker.

The count beside General’s bubbles covers unread messages in hidden rooms. General’s own count follows its name. Unread titles and counts pulse gold together until you catch up. For a steady glow, set **Motion** to **Reduced** or **Off** under **Chat → Visibility**. While reading older messages, choose **First new** to resume at the first new message still available or **Jump to latest** to go to the bottom. Floating whisper alerts show a gold edge and an unread total when space allows. Click one to find the matching message.

Guild Chat restores recent messages after loading screens when **Remember recent guild messages** is enabled. In **Overview**, choose **Classes**, **Levels** or **Ranks**, then pick a bar and a location to open **Members** with the matching players. Switch **Locations** to **Favorites** for online guildmates you’ve starred. Click a name for their card or the speech bubble for a whisper. **Activity** shows changes since your last visit. Choose **Notify when online** on an offline member’s card for a one-time alert this session.

Trade groups offers from Trade, Trade (Services) and verified Trade (Local) channels by player. **Selling** and **Buying** show each player’s latest matching offer. Click the magnifier to search or paste an item link. New offers keep their gold edge and **New** label for 30 seconds. Click the arrow or post count beside a name to expand the listings. Star a linked item and choose **Watched** to find matching offers on this character.

Select **Trade** and press Enter to post to regular Trade. Check the channel name and number below the offers before sending. If the channel changes, select Trade and press Enter again to review your unsent draft.

Outside combat, click an offer to [reply in Whispers](WHISPERS.md#reply-to-a-trade-offer). The field opens ready to type or resumes your draft for that seller. The terms stay above the messages for your reference. Only you see the pin. Nothing sends automatically.

The gold count on the open Trade tab tracks new offers and changed terms while you’re away from the board. The rightmost minus keeps the board active beside General. Close Trade from the window menu to see new posts in General, or turn off **Move Trade messages to the board** under **Chat → Trade** to see them in both places.

| Command | Action |
| --- | --- |
| `/sunder messages` | Open [Whispers](WHISPERS.md). |
| `/sunder favorites` | Show favorite contacts in the people list. |
| `/sunder guild` | Open Guild Chat. |
| `/sunder party`, `/sunder raid` | Open the same group room. In a raid, **[Party]** marks subgroup messages. |
| `/sunder trade` | Open the board to search recent posts or write to regular Trade. |
| `/sunder search`, `/sunder history` | Search across sources or browse this character's conversation log. |
| `/sunder debug` | See Guild recall counts, Trade routing totals and any Guild or Discord action warnings recorded for Sunder this session. Check these before reloading. |
| `/sunder appearance`, `/sunder opacity` | Open fonts and colors or adjust motion and dimming. |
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

Open **Whitelist** in settings. Use Tab to complete a full character name, then confirm it. Choose separately whether to accept their direct invitations, approve their invite suggestions when you lead a party or let them request instance resets. All three permissions start off.

## Install or upgrade

Extract the Sunder folder into `Interface/AddOns`. Restart WoW to discover a new addon folder. Later Lua changes can use `/reload`. Sunder targets WoW Forever. Other clients still require testing.

When moving from ROTBOT Forever, use the manual upgrade ZIP once. It replaces the old executable addon with a data-only loader. Keep the loader enabled through the first Sunder login and a successful logout or reload. Sunder copies the old data once into SunderDB. Subsequent updates only require the Sunder folder. Avoid running two chat replacements together.

See [changes](CHANGELOG.md), [license](LICENSE) and [original Glassy/Glass credits](UPSTREAM_README.md). The bundled libraries retain their own notices.
