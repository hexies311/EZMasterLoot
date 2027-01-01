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
- **Blizzard loot window + Minibar:** Use the added **ROLL** action in Blizzard's master-loot menu, watch the timer and leader on the Minibar, and use Blizzard's **Assign Loot** to award items or **BANK** and **DE** for configured recipients. The Minibar can also announce your saved loot rules or Discord link. This keeps the large window out of the way for routine rolls and assignments.

For the compact workflow, enable **Minibar** in Settings and turn off both **Open when looting** and **Open when rolling**. Then choose an item in Blizzard's loot window, start a combined roll from its master-loot menu, and watch the Minibar for the leader and result before assigning the item. Rolls are tracked and eligible assignments update history and standings even while the main window is closed.

The Minibar is a quick reference, not a replacement for every control. Open the main window to configure settings or announcements, manage standings and history, or use detailed roll controls. Menu **BANK** and **DE** awards show a separate confirmation when enabled, without opening the main window.

## Feature showcase

### Active rolls in the main window
Select an item to move it to the top of the list, then use **Roll MS / OS**, or send it to the configured bank or disenchanter with **Bank** or **Disenchant**. The active roll shows the timer and one row per roll with its rank, a class-color stripe when the class is known, MS/OS tag, +1 count, and roll value. A crown replaces the rank of the sole leader or winner; tied leaders show **TIE**, and interrupted tracking is flagged instead. **Cancel roll** (or **Clear roll** once finished) removes that roll.

**Start an MS/OS roll and award the winner**

![Starting an MS/OS roll, watching the countdown and confirming the award to the winner](screenshots/loot-roll.gif)

**Duplicate drops pass to the next highest roll**

![Awarding two copies of an item, the second to the next highest roller](screenshots/next-winner.gif)

### Blizzard loot window
The master-looter menu adds a **ROLL** action, plus **BANK** and **DE** awards to the configured characters. Award confirmation applies to BANK and DE, and Blizzard's **Assign Loot** and **Request Roll** remain available.

The master-looter menu provides **ROLL**, **BANK**, and **DE** actions alongside Blizzard's options.

**Open when rolling** controls whether menu rolls open the main window. Menu BANK and DE do not open it; their confirmation remains available independently when enabled. To keep the window closed when looting or starting a menu roll, also turn off **Open when looting**. Rolls continue tracking while the window is closed.

Choose **Assign Loot** to select a recipient in Blizzard's panel, which opens beside the loot window and switches sides when needed. Confirmed assignments are recorded in history, and eligible tracked MS awards update +1 standings. The panel uses the EllesmereUI theme when its EZMasterLoot skin is enabled.

**Roll and assign from Blizzard's loot window**

![Starting a roll from Blizzard's master-loot menu and assigning the item to the winner](screenshots/master-looter.gif)

### Minibar
The **EZMasterLoot** Minibar is shown while the main window is closed. The expand button (outward arrows) opens the full window where the Minibar is, and hides and pauses the Minibar; rolls and awards keep being tracked. The window's collapse button (inward arrows, in place of the close button) returns to the Minibar. It uses the same card style as the main window, and new cards slide into view and fade out when cleared. The active card shows the item's icon and quality color, a large countdown, a draining countdown line, and the current leader (with MS/OS tag and roll value) or tie, with class colors when available. Completed winners or ties remain visible for five seconds before fading (change this with **Minibar fade after** in Settings, 1–60 seconds), even if another roll starts; awarded items are marked with a checkmark. The header shortcuts announce loot rules, announce the Discord link, open Settings (without expanding), or expand to the full window. Drag the header to move it or the bottom-right grip to resize it; its position and scale are saved. The bar is enabled by default and can be toggled in Settings.

**Follow rolls without opening the main window** (sample activity from `/ezml demo`)

![Minibar cycling through rolls, a tie, a winner and award results](screenshots/minibar-demo.gif)

### Raid records
Each raid gets its own loot history and +1 standings. See [History and settings](#history-and-settings) for the details.

**Entering a raid starts a record automatically**

![A new Hyjal Summit record recording after entering the raid](screenshots/raid-auto-start.gif)

**Come back and continue today's record**

![Choosing CONTINUE TODAY to resume the Hyjal Summit record](screenshots/raid-continue.gif)

**Or start a second record for the same raid**

![Choosing START NEW to add a second Hyjal Summit record](screenshots/raid-start-new.gif)

### Award history
Browse recent loot and awards by player, or search by item or player. Raid records also include observed group members who received no loot.

**Browse and search past awards**

![Browsing recent awards and searching loot history by item](screenshots/history.gif)

### Recorded roll details
Expand a player and item, then hover over an award to see the saved roll order, roll values, and +1 counts, with the recipient highlighted. Trash icons let you remove a player, item, or individual award after confirmation; a player's icon appears when you hover over or expand their row.

![Expanded loot history with a tooltip showing the roll order, roll values and plus-one counts for an award](screenshots/loot-history-details.png)

### Player standings
View class-colored player names and adjust each +1 count with its **- / +** stepper; the **⋮** button opens **RESET** and **REMOVE**. Delete an individual standing or clear the list without removing loot history.

**Adjust, reset or remove +1 counts**

![Changing, removing and resetting plus-one counts on the Standings tab](screenshots/standings.gif)

### Rules tab
**Announce your loot rules and Discord**

![Rules tab with loot rules and Discord cards and their Announce buttons](screenshots/rules.png)

### Settings window
Configure loot distribution and confirmation, roll timing and MS>OS+1, the group master looter and loot threshold, automatic window behavior, the Minibar, and recent loot listings.

**Set up distribution, rolls and display**

![Changing bank character, roll timer and loot options in Settings](screenshots/settings.gif)

## Installation
1. Extract the `EZMasterLoot` folder into your Forever client's `Interface/AddOns/` directory.
2. Enable EZMasterLoot on the character-select AddOns screen. Enable out-of-date addons if the client flags it.
3. Log in and type `/ezml`.

This is a fresh addon and does not import settings or history from the previous addon. `/ezmasterloot` is also available.

## Getting started
- Left-click the minimap button to show EZMasterLoot. Right-click it to switch between test and live modes; the menu shows the active mode.
- Use `/ezml test` to try simulated loot. Roll on either of the two Fiery Cores, then use GIVE beside two different players to test duplicate awards. Test-mode awards never move real loot; awarded items just leave the sample list, and turning test mode off and on brings them back (clear any tracked rolls first).
- After the selected item is awarded, the next one is selected and moved to the top (its roll is not started for you). While identical copies remain, the selection stays on that item until the last one is gone.
- Use `/ezml demo` to watch sample activity on the Minibar: rolls with countdowns and winners, plus bank and disenchant awards. It loops until you type `/ezml demo` again, and also stops when you start a roll, loot, or switch modes. It needs **Minibar** turned on and no tracked rolls, and it sends no chat, moves no loot and saves no history.
- Use `/ezml live` to return to live loot handling. Test-mode counters are temporary and separate from saved counters. Opening real loot as master looter switches back to live mode automatically and clears any test rolls.
- When you are the designated master looter, open a corpse's loot window to make its eligible items available to EZMasterLoot. The corpse does not need to be your current target. The main window opens by default; disable **Open when looting** in Settings to keep it closed and use the Blizzard menu and Minibar instead.
- The addon window closes when looting ends, even if a roll is active or complete. Disable **Close after looting** in Settings to leave it open between corpses. Loot items clear when looting ends and populate again for eligible loot; the window can still be closed manually.
- Blizzard's Assign Loot panel opens beside the loot window, switching sides when needed. When EllesmereUI's EZMasterLoot skin is enabled, the panel and its player buttons use the same theme; otherwise they retain Blizzard's appearance.
- Auto-loot features in other addons can empty the loot window before you distribute items; turn them off while master looting.
- If live loot is not detected, open a loot window and then use `/ezml lootdebug` to see the loot method and recent loot events. This command does not award loot.
- Drag the bottom-right corner of the window to make it taller or shorter. To make everything bigger or smaller, use **Window size** in Settings (65–150%). Height, size and position are remembered.

## Using EZMasterLoot

### Loot and rolls
The steps below use the main window; see [Choose a workflow](#choose-a-workflow) for the compact Blizzard menu and Minibar approach.

1. Left-click an item to reveal its action buttons and select it for tracking, then use **Roll MS / OS** to start a combined Main Spec and Off Spec roll.
2. Players use `/roll 100` for MS or `/roll 99` for OS. MS always has priority over OS. MS rolls are ranked by lowest +1 count first, then highest roll; OS rolls are ranked by roll value only. Tied leaders are highlighted.
3. Use GIVE (the hand icon) beside an entry to attempt to award the item, or the trash icon on the right to remove that roll. The current leader is highlighted, and the countdown appears above the progress bar. The first valid roll from each character is recorded while their entry remains; removing it allows them to roll again.

Choose **Roll MS / OS** again to restart an active roll, or a completed roll if no copy has been distributed. Its timer and entries reset. Previously awarded recipients remain marked when restarting an active roll; a pending award must resolve first.

The combined roll announces the item and both commands and starts a configurable timer (10 seconds by default); its progress bar moves smoothly as time runs out. In a raid, the remaining time is announced in raid chat at five-second marks (for example, `20s`, `15s`), and the result is announced via raid warning at the deadline. Timers under five seconds have no countdown messages. In a party or solo, announcements use party or say instead.

After time expires, new rolls are ignored. Ties are announced for a reroll, and an empty roll is reported; the item is not awarded automatically. See [Important limitations](#important-limitations) for announcement and award restrictions.

- Select an item and use BANK or DE beneath it to award it to the configured character.
- When identical items occupy separate loot slots and have the same verified loot source, one roll can award multiple copies. After each confirmed award, that player shows **WON**, and you can GIVE a remaining copy to any other roller. The roll clears after its last available copy. Independently started rolls remain separate.
- Blizzard's **Assign Loot** also uses a matching roll for a verified duplicate, records the award when the loot slot clears, and marks the recipient as awarded. A tracked MS participant gets +1 when enabled; a matching OS roll gets no +1, and other assignments are recorded as Assigned. Blizzard's panel cannot be blocked from selecting a previous winner; the addon warns if this happens.
- GIVE, BANK, and DE ask for confirmation by default, showing the item and recipient in a compact dialog above other windows. Use **CONFIRM** or **CANCEL**. Turn off **Confirm awards** in Settings for one-click awards. This setting does not control Blizzard's **Assign Loot** confirmation. Unconfigured BANK and DE controls explain what is needed on hover.
- The Minibar briefly shows award results with the item and recipient, identifying simulated awards and confirmed tracked or Blizzard-panel awards. Untracked BANK and DE submissions are labeled **Award requested** until verified in game.
- Shift-left-click an item while chat is open to insert its link without changing the selection. Test-mode sample items are not linkable.
- Selecting another item or closing loot leaves the roll and timer running. If the window closes, use `/ezml` or the minimap button to view its status. Completed results remain available while you roll for other items.
- Reopening the original loot automatically reconnects each roll when the item and source can be verified. If the source is unavailable or identical drops are ambiguous, select the matching item and use **ATTACH ROLL**, then **CONFIRM ATTACH**, beneath the unlinked roll. Verify the item before confirming. GIVE is unavailable until reattachment; a known different source cannot be attached.
- **Cancel roll** / **Clear roll** removes that item's roll. A roll normally remains until cleared or its last matching copy clears. Clear or distribute tracked rolls before changing modes. Rolls are not saved across `/reload`.

### MS>OS+1 tracking
MS>OS+1 is enabled by default and can be turned off in Settings. When enabled, only Main Spec awards can add +1; OS, BANK, and DE awards do not. The Standings tab lists players who rolled or received an MS award. Use the - / + stepper beside a player to adjust their count (minimum 0). The ⋮ button opens RESET, which sets that player to 0, and REMOVE, which after you confirm DELETE removes that player's record without deleting loot history. Click the trash icon beside the list's heading and CONFIRM to remove the entire list. The reset arrow next to it, followed by CONFIRM, sets every count to 0 and keeps the players listed. A later roll or MS award can create a new record for a deleted player.

Each raid record has its own +1 standings. The standings tab edits the active raid's counts and is headed with that raid's name and date; outside a tracked raid it is headed **Global** and uses the standings not tied to any raid. Previous global standings are preserved and are not imported into raids.

When disabled, MS still takes priority over OS, but each category ranks by highest roll. No +1 records are created or changed, and the +1 controls and roll column are unavailable. Existing records are preserved for when the option is re-enabled. Changes are blocked until active rolls are awarded or reset and pending awards are resolved. Saved roll histories retain each player's category and the rules and +1 values used for each award.

### Loot rules and Discord
The **Rules** tab has separate cards for your loot rules and Discord link, each with a byte counter. Both save automatically and pasted line breaks become spaces; use the **ANNOUNCE** button on either card to send its text to raid chat. Each announcement must fit in one message (255 bytes). You must be in a raid; test mode prints a preview locally instead of sending it.

### History and settings
- Entering a raid with no matching record automatically creates a raid record, even before a lockout is available. The addon requests lockout information on entry and after encounters, and links the record when a lockout becomes available. A known lockout resumes its existing record; a different lockout starts a separate record.
- The **History** tab opens a list of every raid record grouped by raid week (reset is Tuesday 7am Pacific, adjusted for daylight saving time) with its date and item count. **Global**, at the top, combines every raid's loot with unsorted loot (awards not in any raid). Deleting an award or a player's item in Global removes it from every record that holds it. Click a card to expand its loot underneath; the other cards are hidden until you click it again to close it.
- When returning to a raid with an unlinked record, the addon opens **History** with a **Not recording yet** prompt: choose **CONTINUE** (with the record's date) to resume the latest matching record, or **START NEW**. To resume a different one, open its card and choose **USE**. If existing records require a lockout lookup, the addon waits for the response; if it does not arrive or contains no matching lockout, it asks you to choose instead of creating a duplicate. START NEW on the prompt can also start a separate record for the same lockout. Addon rolls and BANK/DE are blocked while a choice is required; native assignments made meanwhile are saved as unsorted loot (listed under **Global**) with a warning. If a lockout conflicts with another record, choose explicitly; records are not automatically merged.
- Each record keeps the group roster observed while that raid is active, including members with no awards and members who later leave. It is not a verified attendance log: group members outside the instance can be included, and members present before tracking began can be missed. History shows saved +1 counts beside players when available.
- Existing history is kept as unsorted loot, alongside awards outside tracked raids. Records and awards remain until deleted; there is no 200-award storage cap. The trash icon on a raid card in the list, followed by **CONFIRM**, removes that inactive raid and its roster, awards, and standings. The trash icon on **Global**, followed by **CONFIRM**, clears only unsorted loot; raid records are untouched.
- History shows recent awards above the player list, including repeated items. Choose how many awards to include (1-200, default 3) in Settings; the panel shows three rows at a time and scrolls independently. Recent awards include all players in the selected history and are not filtered by search; hover over an award for its full recipient, method, roll, and date. Expand a player and item, then hover over an award to see its date, time, and saved roll list; the recipient is highlighted when identifiable in the list. Use the mouse wheel over the award to scroll a long preview. Hover over an item for its latest award date and method. The list preserves the order, rolls, and +1 counts shown when awarded. Older awards have no saved roll list. Searching for an item shows matching items expanded with all their recipients; items can be collapsed individually. If no item matches, matching players show all their awards.
- Click the trash icon on a player, item, or individual award and confirm DELETE to remove its history, or choose CANCEL. A player row removes that player's awards; an item under a player removes only that player's awards for the item. An item in search results removes that item's awards for all players. An award row removes only that award. These actions do not change +1 standings.
- Drag the scrollbar thumb or use the mouse wheel to navigate longer lists.
- Player names use class colors when known. Class information is retained for +1 and history records; older records without a known class use the default color until the player can be identified in the group. Test-mode sample names use the default color unless they match a known player.
- Click the gear icon to open Settings, organized into Distribution, Rolls, Group Loot, and Display. Group leaders can choose a group member as master looter; this requests Master Loot for the group, so verify the game's loot setting afterward. Change it outside combat and outside test mode. The quality-colored buttons set the group loot threshold. Every setting saves automatically: text and number fields on focus loss or Enter (Escape discards the edit), and toggles immediately. Adjust the roll timer with its - / + buttons or by typing; changes apply to the next roll. **Open when looting**, **Open when rolling**, **Close after looting**, and **Minibar** are on by default. These options do not affect manual opening or tracking. Press Escape to close Settings, the award confirmation (without awarding), or the minimap menu; the next press closes the main window. In a text field, the first press leaves the field. The Minibar stays open.
- Use `/ezml history` to open History or `/ezml settings` to open Settings.

## Important limitations
- **One timer at a time.** Plain `/roll` messages do not identify their item. Wait for the current timer to finish before rolling for a different item. A completed roll with a distributed copy must be cleared or distributed before rerolling.
- **Roll parsing is English-client dependent** and should be tested with the exact system message format on your client.
- **Master loot only.** The recipient must appear in the game's current master-loot candidate list. The addon uses the built-in `GiveMasterLoot` action; it cannot bypass the game's eligibility rules.
- **Protected action / chat restrictions.** Forever may restrict chat messaging or loot actions in some states. If the client blocks an action, perform it after leaving combat or use the game's normal loot UI.
- **Countdown delivery.** Raid warnings require raid leader or assistant; otherwise results fall back to raid chat. Chat restrictions can prevent announcements, and frame delays can skip countdown numbers rather than sending them late. Test mode prints simulated announcements locally.
- **Award confirmation.** Live GIVE and Blizzard Assign Loot history are recorded when the pending slot clears; eligible MS awards also add +1. The event does not identify the recipient, so verify the award. If confirmation fails or slots shift while an award is pending, the roll is unlinked and must be verified before reattachment; history and +1 are not updated. Addon BANK and DE history is recorded when the action is submitted. Test-mode counters are temporary and separate from saved counters.
- **Raid identity.** Automatic matching uses the character's saved lockout for the instance and difficulty; the addon cannot independently verify that it is the particular group copy currently entered. Check the selected record, especially when joining another group. Use START NEW, CONTINUE, or USE when appropriate. New simulated awards are marked as test awards, kept as unsorted loot, and never added to a real raid.
- **Local records.** +1 records are local to this addon and are not synchronized with other players. Player names are matched case-insensitively without realm suffixes, as with roll tracking.
- The custom list reads the open loot slots; the game and other addons may also show their loot windows.
- **Addon precedence.** Addons cannot bypass protected master-loot functions or guarantee overriding another addon. The game's loot distribution API remains authoritative.
- **Client verification.** In-game events, roll text, master-loot candidate mapping, and assignment actions need validation on your client.

## Credits
Trash icon adapted from [Feather Icons](https://feathericons.com/) by Cole Bemis ([MIT license](media/FEATHER-LICENSE.txt)).
Megaphone, reset, and give icons adapted from [Lucide](https://lucide.dev/) ([ISC license](media/LUCIDE-LICENSE.txt)). Discord fallback icon adapted from [Simple Icons](https://simpleicons.org/) ([CC0 1.0](https://github.com/simple-icons/simple-icons/blob/develop/LICENSE.md)); Discord is a trademark of Discord Inc.

## Developer testing
Run `lua tests\run.lua` from the addon directory with Lua 5.1, or run an individual suite such as `lua tests\minibar_test.lua`. The feature suites use isolated WoW mocks in `tests\support`. Use an actual Lua 5.1 runtime to catch compiler limits such as the 60-upvalue limit. The tests do not replace in-game testing.
