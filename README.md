# EZMasterLoot 0.2.0

A Master Loot helper for World of Warcraft: Forever (Interface 16001). This is a starting build; test it in a low-stakes group before using it in a raid.

## Table of contents
- [Feature showcase](#feature-showcase)
- [Installation](#installation)
- [Getting started](#getting-started)
- [Using EZMasterLoot](#using-ezmasterloot)
  - [Loot and rolls](#loot-and-rolls)
  - [MS>OS+1 tracking](#msos1-tracking)
  - [History and settings](#history-and-settings)
- [Important limitations](#important-limitations)
- [Developer testing](#developer-testing)

## Feature showcase

### Active rolls
Select an item to start an MS or OS roll, or send it to the configured bank or disenchanter. The active roll shows the timer, leader, player rolls, and +1 priority.

![Selected loot item with an active main spec roll, timer, leader, and player rolls](screenshots/loot-roll.png)

### Award history
Browse recent loot and awards by player, or search by item or player.

![Loot history showing recent awards and the player list](screenshots/loot-history.png)

### Recorded roll details
Expand a player and item, then hover over an award to see the saved rolls and highlighted recipient.

![Expanded award history with a tooltip showing the recorded rolls](screenshots/loot-history-details.png)

### Player standings
View and adjust each player's +1 count, reset an individual count, or clear the list.

![Player standings showing class-colored names, plus-one counts, and adjustment buttons](screenshots/ms-os-plus-one.png)

### Settings window
Configure loot distribution, roll timing, MS>OS+1, the loot threshold, display options, and recent history.

![Settings window showing loot distribution, roll, threshold, and display options](screenshots/settings.png)

## Installation
1. Extract the `EZMasterLoot` folder into your Forever client's `Interface/AddOns/` directory.
2. Enable EZMasterLoot on the character-select AddOns screen. Enable out-of-date addons if the client flags it.
3. Log in and type `/ezml`.

This is a fresh addon and does not import settings or history from the previous addon. `/ezmasterloot` is also available.

## Getting started
- Left-click the minimap button to show EZMasterLoot. Right-click it to switch between test and live modes; the menu shows the active mode.
- Use `/ezml test` to try simulated loot. Select a sample item, choose MS or OS, then use GIVE beside a simulated roll. Test-mode awards are print-only and never move real loot.
- Use `/ezml live` to return to live loot handling. Test-mode counters are temporary and separate from saved counters.
- When you are the designated master looter, open a corpse's loot window to display EZMasterLoot's loot list. The corpse does not need to be your current target.
- In Settings, enable **Keep window open after looting** to leave the addon window open between corpses. Loot items clear when looting ends and populate again for eligible loot. The window can still be closed manually.
- Auto-loot features in other addons can empty the loot window before you distribute items; turn them off while master looting.
- If live loot is not detected, open a loot window and then use `/ezml lootdebug` to see the loot method and recent loot events. This command does not award loot.
- Drag the bottom-right corner of the window to resize it. Its size and position are remembered.

## Using EZMasterLoot

### Loot and rolls
1. Left-click an item to reveal its action buttons and select it for tracking, then use MS or OS to start a Main Spec or Off Spec roll.
2. Players use `/roll 100`. MS rolls are ranked by lowest +1 count first, then highest roll; OS rolls are ranked by roll value only. Each entry shows the player's count, and tied leaders are highlighted.
3. Use GIVE beside an entry to attempt to award the item, or X to remove that roll. The current leader is highlighted, and the summary shows the countdown, leader, and ties. The first valid roll from each character is recorded while their entry remains; removing it allows them to roll again.

MS and OS announce the item and start a configurable timer (10 seconds by default); its progress bar moves smoothly as time runs out. In a raid, the remaining time is announced in raid chat at five-second marks (for example, `20s`, `15s`), and the result is announced via raid warning at the deadline. Timers under five seconds have no countdown messages. In a party or solo, announcements use party or say instead.

After time expires, new rolls are ignored. Ties are announced for a reroll, and an empty roll is reported; the item is not awarded automatically. See [Important limitations](#important-limitations) for announcement and award restrictions.

- Select an item and use BANK or DE beneath it to award it to the configured character.
- GIVE, BANK, and DE ask for confirmation by default, showing the item and recipient. Use the green check to confirm or the red X to cancel. Turn off **Confirm awards** in Settings for one-click awards. Unconfigured BANK and DE controls explain what is needed on hover.
- Shift-left-click an item while chat is open to insert its link without changing the selection. Test-mode sample items are not linkable.
- Selecting another item or closing loot leaves the roll and timer running; the window stays open to show its status. Completed results remain available while you roll for other items.
- Reopening the original loot automatically reconnects each roll when the item and source can be verified. If the source is unavailable or identical drops are ambiguous, select the matching item and use **ATTACH ROLL**, then **CONFIRM ATTACH**, beneath the unlinked roll. Verify the item before confirming. GIVE is unavailable until reattachment; a known different source cannot be attached.
- RESET clears that item's roll. A live roll remains until reset or its loot slot clears; test-mode awards clear it immediately. Reset or distribute tracked rolls before changing modes. Rolls are not saved across `/reload`.

### MS>OS+1 tracking
MS>OS+1 is enabled by default and can be turned off in Settings. When enabled, only Main Spec awards can add +1; OS, BANK, and DE awards do not. The Player Standings tab lists players who rolled or received an MS award. Use +, -, or RESET beside a player to adjust their count (minimum 0), or use CLEAR ALL and CONFIRM to remove the entire list.

When disabled, MS and OS rolls both rank by highest roll, no +1 records are created or changed, and the +1 controls and roll column are unavailable. Existing records are preserved for when the option is re-enabled. Changes are blocked until active rolls are awarded or reset and pending awards are resolved. Saved roll histories retain the rules and +1 values used for each award.

### History and settings
- History shows recent awards above the player list, including repeated items. Choose how many awards to include (1-200, default 3) in Settings; the panel shows three rows at a time and scrolls independently. Recent awards always include all players and are not filtered by search; hover over an award for its full recipient, method, roll, and date. Expand a player and item, then hover over an award to see its date, time, and saved roll list; the recipient is highlighted when identifiable in the list. Use the mouse wheel over the award to scroll a long preview. Hover over an item for its latest award date and method. The list preserves the order, rolls, and +1 counts shown when awarded. Older awards have no saved roll list. Searching for an item shows matching items expanded with all their recipients; items can be collapsed individually. If no item matches, matching players show all their awards. CLEAR removes all loot history.
- Drag the scrollbar thumb or use the mouse wheel to navigate longer lists.
- Player names use class colors when known. Class information is retained for +1 and history records; older records without a known class use the default color until the player can be identified in the group. Test-mode sample names use the default color unless they match a known player.
- Click the gear icon to open Settings, organized into loot distribution, rolls and standings, WoW loot settings, and display and history. Character names save on focus loss or Enter; numeric fields save on Enter or with SAVE. Timer changes apply to the next roll. Toggles apply immediately. The quality-colored threshold buttons immediately set the group loot threshold. Turn off **Subtle winner animation** to disable the brief winner highlight. **Keep window open after looting** is off by default; it does not automatically open the window at login.
- Use `/ezml history` to open History or `/ezml settings` to open Settings.

## Important limitations
- **One timer at a time.** Plain `/roll` messages do not identify their item. Wait for the current timer to finish before starting another; reset or distribute an item's previous roll before rerolling it.
- **Roll parsing is English-client dependent** and should be tested with the exact system message format on your client.
- **Master loot only.** The recipient must appear in the game's current master-loot candidate list. The addon uses the built-in `GiveMasterLoot` action; it cannot bypass the game's eligibility rules.
- **Protected action / chat restrictions.** Forever may restrict chat messaging or loot actions in some states. If the client blocks an action, perform it after leaving combat or use the game's normal loot UI.
- **Countdown delivery.** Raid warnings require raid leader or assistant; otherwise results fall back to raid chat. Chat restrictions can prevent announcements, and frame delays can skip countdown numbers rather than sending them late. Test mode prints simulated announcements locally.
- **Award confirmation.** A live MS award adds +1 when its pending loot slot clears; the client event does not identify the recipient, so verify the award. If the loot window closes or confirmation times out after 10 seconds, no +1 is added. Test-mode counters are temporary and separate from saved counters.
- **Local records.** +1 records are local to this addon and are not synchronized with other players. Player names are matched case-insensitively without realm suffixes, as with roll tracking.
- The custom list reads the open loot slots; the game and other addons may also show their loot windows.
- **Addon precedence.** Addons cannot bypass protected master-loot functions or guarantee overriding another addon. The game's loot distribution API remains authoritative.
- **Client verification.** In-game events, roll text, master-loot candidate mapping, and assignment actions need validation on your client.

## Developer testing
Run `lua tests\ui_test.lua` from the addon directory with Lua 5.1. The tests mock the WoW UI and do not replace in-game testing.
