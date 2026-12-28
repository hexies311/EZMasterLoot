# EZMasterLoot 0.2.1

A Master Loot helper for World of Warcraft: Forever (Interface 16001). This is a starting build; test it in a low-stakes group before using it in a raid.

## Table of contents
- [Choose a workflow](#choose-a-workflow)
- [Feature showcase](#feature-showcase)
- [Installation](#installation)
- [Getting started](#getting-started)
- [Using EZMasterLoot](#using-ezmasterloot)
  - [Loot and rolls](#loot-and-rolls)
  - [MS>OS+1 tracking](#msos1-tracking)
  - [Loot rules and Discord](#loot-rules-and-discord)
  - [History and settings](#history-and-settings)
- [Important limitations](#important-limitations)
- [Credits](#credits)
- [Developer testing](#developer-testing)

## Choose a workflow

- **Main window:** Manage loot and rolls, awards, player standings, history, loot rules, and settings in one place.
- **Blizzard loot window + Minibar:** Use the added **MS** and **OS** actions in Blizzard's master-loot menu to start rolls, watch the timer and leader on the Minibar, and use Blizzard's **Assign Loot** to award items or **BANK** and **DE** for configured recipients. The Minibar can also announce your saved loot rules or Discord link. This keeps the large window out of the way for routine rolls and assignments.

For the compact workflow, enable **Minibar** in Settings and turn off both **Automatically open when looting** and **Automatically open when rolling**. Then choose an item in Blizzard's loot window, start an **MS** or **OS** roll from its master-loot menu, and watch the Minibar for the leader and result before assigning the item. Rolls are tracked and eligible assignments update history and standings even while the main window is closed.

The Minibar is a quick reference, not a replacement for every control. Open the main window to configure settings or announcements, manage standings and history, or use detailed roll controls. Menu **BANK** and **DE** awards show a separate confirmation when enabled, without opening the main window.

## Feature showcase

### Active rolls in the main window
Select an item to start an MS or OS roll, or send it to the configured bank or disenchanter. The active roll shows the timer, leader, player rolls, and +1 priority.

![Selected loot item with an active main spec roll, leader, player rolls, and award controls](screenshots/loot-roll.png)

### Minibar
The translucent **EZMasterLoot** bar stays visible when the main window is closed. It shows the running item's roll type, remaining time, and current leader or tie, with class colors when available. Completed winners or ties remain visible for five seconds, even if another roll starts. The header shortcuts announce loot rules, announce the Discord link, or open the main window. Drag the header to move it or the bottom-right grip to resize it; its position and scale are saved. The bar is enabled by default and can be toggled in Settings.

**Active roll**

![Minibar showing an active main spec roll with five seconds remaining](screenshots/minibar-active-roll.png)

**Completed roll**

![Minibar showing the winner of a completed main spec roll](screenshots/minibar-winner.png)

### Blizzard loot window
The master-looter menu adds color-coded **MS** and **OS** roll actions, plus **BANK** and **DE** awards to the configured characters. Award confirmation applies, and Blizzard's **Assign Loot** and **Request Roll** remain available.

![Blizzard master-looter menu with MS, OS, BANK, and DE actions](screenshots/blizzard-loot-menu.png)

**Automatically open when rolling** controls whether menu MS and OS rolls open the main window. Menu BANK and DE do not open it; their confirmation remains available independently when enabled. To keep the window closed when looting or starting a menu roll, also turn off **Automatically open when looting**. Rolls continue tracking while the window is closed.

Choose **Assign Loot** to select a recipient in Blizzard's panel, which opens beside the loot window and switches sides when needed. Confirmed assignments are recorded in history, and eligible tracked MS awards update +1 standings. The panel uses the EllesmereUI theme when its EZMasterLoot skin is enabled.

![Blizzard loot window beside the skinned Assign Loot recipient panel](screenshots/blizzard-assign-loot.png)

### Award history
Browse recent loot and awards by player, or search by item or player.

![Loot history showing search, recent awards, and player rows with delete controls](screenshots/loot-history.png)

### Recorded roll details
Expand a player and item, then hover over an award to see the saved roll order, roll values, and +1 counts, with the recipient highlighted. Trash icons let you remove a player, item, or individual award after confirmation.

![Expanded loot history with delete controls and a tooltip showing recorded rolls and plus-one counts](screenshots/loot-history-details.png)

### Player standings
View class-colored player names and adjust each +1 count with **+**, **-**, or **RESET**. Delete an individual standing or clear the list without removing loot history.

![Player standings with class-colored names, plus-one adjustment buttons, and delete controls](screenshots/ms-os-plus-one.png)

### Settings window
Configure loot distribution and confirmation, roll timing and MS>OS+1, the group master looter and loot threshold, automatic window behavior, the Minibar, and recent loot listings.

![Current settings window showing loot distribution, master looter, threshold, and display options](screenshots/settings.png)

## Installation
1. Extract the `EZMasterLoot` folder into your Forever client's `Interface/AddOns/` directory.
2. Enable EZMasterLoot on the character-select AddOns screen. Enable out-of-date addons if the client flags it.
3. Log in and type `/ezml`.

This is a fresh addon and does not import settings or history from the previous addon. `/ezmasterloot` is also available.

## Getting started
- Left-click the minimap button to show EZMasterLoot. Right-click it to switch between test and live modes; the menu shows the active mode.
- Use `/ezml test` to try simulated loot. Roll on either of the two Fiery Cores, then use GIVE beside two different players to test duplicate awards. Test-mode awards never move real loot.
- Use `/ezml live` to return to live loot handling. Test-mode counters are temporary and separate from saved counters.
- When you are the designated master looter, open a corpse's loot window to make its eligible items available to EZMasterLoot. The corpse does not need to be your current target. The main window opens by default; disable **Automatically open when looting** in Settings to keep it closed and use the Blizzard menu and Minibar instead.
- The addon window closes when looting ends, even if a roll is active or complete. Disable **Automatically Close** in Settings to leave it open between corpses. Loot items clear when looting ends and populate again for eligible loot; the window can still be closed manually.
- Blizzard's Assign Loot panel opens beside the loot window, switching sides when needed. When EllesmereUI's EZMasterLoot skin is enabled, the panel and its player buttons use the same theme; otherwise they retain Blizzard's appearance.
- Auto-loot features in other addons can empty the loot window before you distribute items; turn them off while master looting.
- If live loot is not detected, open a loot window and then use `/ezml lootdebug` to see the loot method and recent loot events. This command does not award loot.
- Drag the bottom-right corner of the window to resize it. Its size and position are remembered.

## Using EZMasterLoot

### Loot and rolls
The steps below use the main window; see [Choose a workflow](#choose-a-workflow) for the compact Blizzard menu and Minibar approach.

1. Left-click an item to reveal its action buttons and select it for tracking, then use MS or OS to start a Main Spec or Off Spec roll.
2. Players use `/roll 100`. MS rolls are ranked by lowest +1 count first, then highest roll; OS rolls are ranked by roll value only. Each entry shows the player's count, and tied leaders are highlighted.
3. Use GIVE beside an entry to attempt to award the item, or the trash icon on the right to remove that roll. The current leader is highlighted, and the summary shows the countdown, leader, and ties. The first valid roll from each character is recorded while their entry remains; removing it allows them to roll again.

Choose MS or OS again to restart an active roll, or a completed roll if no copy has been distributed. Its timer and entries reset. Previously awarded recipients remain marked when restarting an active roll; a pending award must resolve first.

MS and OS announce the item and start a configurable timer (10 seconds by default); its progress bar moves smoothly as time runs out. In a raid, the remaining time is announced in raid chat at five-second marks (for example, `20s`, `15s`), and the result is announced via raid warning at the deadline. Timers under five seconds have no countdown messages. In a party or solo, announcements use party or say instead.

After time expires, new rolls are ignored. Ties are announced for a reroll, and an empty roll is reported; the item is not awarded automatically. See [Important limitations](#important-limitations) for announcement and award restrictions.

- Select an item and use BANK or DE beneath it to award it to the configured character.
- When identical items occupy separate loot slots and have the same verified loot source, one roll can award multiple copies. After each confirmed award, that player shows **WON**, and you can GIVE a remaining copy to any other roller. The roll clears after its last available copy. Independently started rolls remain separate.
- Blizzard's **Assign Loot** also uses a matching roll for a verified duplicate, records the award when the loot slot clears, and marks the recipient as awarded. A tracked MS participant gets +1 when enabled; a matching OS roll gets no +1, and other assignments are recorded as Assigned. Blizzard's panel cannot be blocked from selecting a previous winner; the addon warns if this happens.
- GIVE, BANK, and DE ask for confirmation by default, showing the item and recipient. Use the green check to confirm or the red X to cancel. Turn off **Confirm awards** in Settings for one-click awards. Unconfigured BANK and DE controls explain what is needed on hover.
- Shift-left-click an item while chat is open to insert its link without changing the selection. Test-mode sample items are not linkable.
- Selecting another item or closing loot leaves the roll and timer running. If the window closes, use `/ezml` or the minimap button to view its status. Completed results remain available while you roll for other items.
- Reopening the original loot automatically reconnects each roll when the item and source can be verified. If the source is unavailable or identical drops are ambiguous, select the matching item and use **ATTACH ROLL**, then **CONFIRM ATTACH**, beneath the unlinked roll. Verify the item before confirming. GIVE is unavailable until reattachment; a known different source cannot be attached.
- RESET clears that item's roll. A roll normally remains until reset or its last matching copy clears. Reset or distribute tracked rolls before changing modes. Rolls are not saved across `/reload`.

### MS>OS+1 tracking
MS>OS+1 is enabled by default and can be turned off in Settings. When enabled, only Main Spec awards can add +1; OS, BANK, and DE awards do not. The Player Standings tab lists players who rolled or received an MS award. Use +, -, or RESET beside a player to adjust their count (minimum 0). Click the trash icon and confirm DELETE to remove that player's record without deleting loot history, or use CLEAR ALL and CONFIRM to remove the entire list. A later roll or MS award can create a new record for a deleted player.

When disabled, MS and OS rolls both rank by highest roll, no +1 records are created or changed, and the +1 controls and roll column are unavailable. Existing records are preserved for when the option is re-enabled. Changes are blocked until active rolls are awarded or reset and pending awards are resolved. Saved roll histories retain the rules and +1 values used for each award.

### Loot rules and Discord
The **Loot Rules** tab has separate fields for your loot rules and Discord link. Both save automatically; use the **ANNOUNCE** button beside either field to send its text to raid chat. Each announcement must fit in one message (255 bytes). You must be in a raid; test mode prints a preview locally instead of sending it.

### History and settings
- History shows recent awards above the player list, including repeated items. Choose how many awards to include (1-200, default 3) in Settings; the panel shows three rows at a time and scrolls independently. Recent awards always include all players and are not filtered by search; hover over an award for its full recipient, method, roll, and date. Expand a player and item, then hover over an award to see its date, time, and saved roll list; the recipient is highlighted when identifiable in the list. Use the mouse wheel over the award to scroll a long preview. Hover over an item for its latest award date and method. The list preserves the order, rolls, and +1 counts shown when awarded. Older awards have no saved roll list. Searching for an item shows matching items expanded with all their recipients; items can be collapsed individually. If no item matches, matching players show all their awards. CLEAR removes all loot history.
- Click the trash icon on a player, item, or individual award and confirm DELETE to remove its history, or choose CANCEL. A player row removes that player's awards; an item under a player removes only that player's awards for the item. An item in search results removes that item's awards for all players. An award row removes only that award. These actions do not change +1 standings.
- Drag the scrollbar thumb or use the mouse wheel to navigate longer lists.
- Player names use class colors when known. Class information is retained for +1 and history records; older records without a known class use the default color until the player can be identified in the group. Test-mode sample names use the default color unless they match a known player.
- Click the gear icon to open Settings, organized into loot distribution, rolls and standings, WoW loot settings, and display and history. Group leaders can choose a group member as master looter; this requests Master Loot for the group, so verify the game's loot setting afterward. Change it outside combat and outside test mode. The quality-colored buttons set the group loot threshold. Character names save on focus loss or Enter; numeric fields save on Enter or with SAVE. Timer changes apply to the next roll. Toggles apply immediately. **Automatically open when looting**, **Automatically open when rolling**, **Automatically Close**, and **Minibar** are on by default. These options do not affect manual opening or tracking.
- Use `/ezml history` to open History or `/ezml settings` to open Settings.

## Important limitations
- **One timer at a time.** Plain `/roll` messages do not identify their item. Wait for the current timer to finish before rolling for a different item. A completed roll with a distributed copy must be reset or distributed before rerolling.
- **Roll parsing is English-client dependent** and should be tested with the exact system message format on your client.
- **Master loot only.** The recipient must appear in the game's current master-loot candidate list. The addon uses the built-in `GiveMasterLoot` action; it cannot bypass the game's eligibility rules.
- **Protected action / chat restrictions.** Forever may restrict chat messaging or loot actions in some states. If the client blocks an action, perform it after leaving combat or use the game's normal loot UI.
- **Countdown delivery.** Raid warnings require raid leader or assistant; otherwise results fall back to raid chat. Chat restrictions can prevent announcements, and frame delays can skip countdown numbers rather than sending them late. Test mode prints simulated announcements locally.
- **Award confirmation.** Live GIVE and Blizzard Assign Loot history are recorded when the pending slot clears; eligible MS awards also add +1. The event does not identify the recipient, so verify the award. If confirmation fails or slots shift while an award is pending, the roll is unlinked and must be verified before reattachment; history and +1 are not updated. Addon BANK and DE history is recorded when the action is submitted. Test-mode counters are temporary and separate from saved counters.
- **Local records.** +1 records are local to this addon and are not synchronized with other players. Player names are matched case-insensitively without realm suffixes, as with roll tracking.
- The custom list reads the open loot slots; the game and other addons may also show their loot windows.
- **Addon precedence.** Addons cannot bypass protected master-loot functions or guarantee overriding another addon. The game's loot distribution API remains authoritative.
- **Client verification.** In-game events, roll text, master-loot candidate mapping, and assignment actions need validation on your client.

## Credits
Trash icon adapted from [Feather Icons](https://feathericons.com/) by Cole Bemis ([MIT license](media/FEATHER-LICENSE.txt)).
Megaphone icon adapted from [Lucide](https://lucide.dev/) ([ISC license](media/LUCIDE-LICENSE.txt)). Discord fallback icon adapted from [Simple Icons](https://simpleicons.org/) ([CC0 1.0](https://github.com/simple-icons/simple-icons/blob/develop/LICENSE.md)); Discord is a trademark of Discord Inc.

## Developer testing
Run `lua tests\run.lua` from the addon directory with Lua 5.1, or run an individual suite such as `lua tests\minibar_test.lua`. The feature suites use isolated WoW mocks in `tests\support`. Use an actual Lua 5.1 runtime to catch compiler limits such as the 60-upvalue limit. The tests do not replace in-game testing.
