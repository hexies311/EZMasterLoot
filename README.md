<h1><img align="right" src="screenshots/tagline.svg" alt="A Master Loot helper for World of Warcraft: Forever" width="360">EZMasterLoot 0.5.0-beta.2</h1>

<img src="screenshots/logo.png" alt="EZMasterLoot goblin logo" width="240">

## Table of contents
- [Choose a workflow](#choose-a-workflow)
- [Feature showcase](#feature-showcase)
  - [Running loot rolls](#running-loot-rolls)
  - [History and standings](#history-and-standings)
  - [Loot sharing](#loot-sharing)
  - [Rules and settings](#rules-and-settings)
- [Installation](#installation)
- [Getting started](#getting-started)
- [Using EZMasterLoot](#using-ezmasterloot)
  - [Loot and rolls](#loot-and-rolls)
  - [MS>OS+1 tracking](#msos1-tracking)
  - [Loot rules and Discord](#loot-rules-and-discord)
  - [Raid records and history](#raid-records-and-history)
  - [Settings and controls](#settings-and-controls)
- [Important limitations](#important-limitations)
- [Credits](#credits)
- [Developer testing](#developer-testing)

## Choose a workflow

| Workflow | How it works | Best for |
|---|---|---|
| **Main window** | Loot, rolls, awards, standings, history, rules and settings in one place | Full control |
| **Blizzard loot window + Minibar** | Roll and assign from Blizzard's loot window and watch the result on a small bar | Keeping the screen clear |

To use the compact workflow:
1. In Settings, turn on **Minibar** and turn off **Open When Looting** and **Open When Rolling**.
2. Click an item in Blizzard's loot window and choose **ROLL**.
3. Watch the Minibar for the leader and result.
4. Award with **Assign Loot**, **BANK** or **DE**.

History and standings update even while the main window is closed.

## Feature showcase

### Running loot rolls

#### Active rolls in the main window
- Select an item, then choose **Roll MS / OS**, **Bank** or **Disenchant**.
- Each roll shows its rank, MS/OS tag, +1 count and value, with a class-color stripe.
- A crown marks the leader or winner, and tied leaders show **TIE**.
- **Cancel roll** (**Clear roll** once finished) removes it.

**Start an MS/OS roll and award the winner**

![Starting an MS/OS roll, watching the countdown and confirming the award to the winner](screenshots/loot-roll.gif)

**Duplicate drops pass to the next highest roll**

![Awarding two copies of an item, the second to the next highest roller](screenshots/next-winner.gif)

#### Blizzard loot window
- Blizzard's master-loot menu gains **ROLL**, **BANK** and **DE**. **Assign Loot** and **Request Roll** still work.
- **Assign Loot** opens Blizzard's player panel beside the loot window. Confirmed awards go into history and update +1 standings.
- **BANK** and **DE** never open the main window. They still ask for confirmation if that setting is on.

**Roll and assign from Blizzard's loot window**

![Starting a roll from Blizzard's master-loot menu and assigning the item to the winner](screenshots/master-looter.gif)

#### Minibar
A small bar shown while the main window is closed. It is on by default.

- **Shows:** the item, countdown and current leader. Winners stay for 5 seconds (1–60 in **Minibar Fade After**), and a checkmark means awarded.
- **Item details:** hover over a card to see the item's tooltip.
- **Shortcuts:** announce loot rules, announce Discord, open Settings or expand to the full window.
- **Move and resize:** drag the header or the bottom-right grip. Both are saved.
- **Switch views:** the arrow buttons swap between the Minibar and the main window. Rolls keep tracking either way.

**Follow rolls without opening the main window** (sample activity from `/ezml demo`)

![Minibar cycling through rolls, a tie, a winner and award results](screenshots/minibar-demo.gif)

### History and standings

#### Award history
Browse recent loot and awards by player, or search by item or player. Raid records also include observed group members who received no loot.

**Browse and search past awards**

![Browsing recent awards and searching loot history by item](screenshots/history.gif)

#### Recorded roll details
Expand a player and item, then hover over an award to see who rolled what and their +1 counts. Trash icons delete a player, item or single award after you confirm.

![Expanded loot history with a tooltip showing the roll order, roll values and plus-one counts for an award](screenshots/loot-history-details.png)

#### Raid records
Each raid gets its own loot history and +1 standings. See [Raid records and history](#raid-records-and-history) for the details.

**Entering a raid starts a record automatically**

![A new Hyjal Summit record recording after entering the raid](screenshots/raid-auto-start.gif)

**Come back and continue today's record**

![Choosing CONTINUE TODAY to resume the Hyjal Summit record](screenshots/raid-continue.gif)

**Or start a second record for the same raid**

![Choosing START NEW to add a second Hyjal Summit record](screenshots/raid-start-new.gif)

#### Player standings
Use **- / +** to change a +1 count, and **⋮** to **RESET** or **REMOVE** a player. None of this deletes loot history.

**Adjust, reset or remove +1 counts**

![Changing, removing and resetting plus-one counts on the Standings tab](screenshots/standings.gif)

### Loot sharing
Group members who use EZMasterLoot can follow the loot master's loot, rolls, history, standings and rules live. Viewers can look but not change anything. In each recording below, the viewer is on the left and the loot master is on the right.

#### 1. Set it up
- Everyone needs a version of EZMasterLoot that has sharing, installed and enabled.
- Join the same party or raid with the game's loot method set to **Master Loot**.
- Leave **Sharing** on, under **Group** in Settings. It is on by default for both the loot master and viewers; there is nothing else to pair or choose.
- To try it with a friend without real loot, the loot master can use `/ezml test`. Viewers stay in live mode (`/ezml live`).

#### 2. Check the status light
The light to the left of the **EZMasterLoot** title, on the main window and the Minibar, shows the state of sharing. Hover over it for details, or click it to turn sharing off or on.

| Light | Loot master | Viewer |
|---|---|---|
| **Green** | At least one viewer is connected | Receiving the loot master's loot |
| **Yellow** | Sharing is on, but no viewer is connected | Sharing is on, but nothing is being received |
| **Red** | Sharing is off | Sharing is off |

**Turning sharing on and off**

![The status light changing between red, yellow and green as each player turns sharing on](screenshots/sharing-status-light.gif)

A viewer who turns sharing off disconnects at once. One who logs out or leaves the group can take up to 45 seconds to drop off the loot master's light.

#### 3. Follow the rolls
The viewer's **Loot** tab lists the loot master's items and shows the active roll with its timer, entries and result.

**A roll as the viewer sees it**

![The loot master starting a roll while the viewer watches the entries arrive](screenshots/sharing-live-roll.gif)

With the window minimized, the viewer's Minibar follows the same roll and shows who was awarded each item.

**Following from the Minibar**

![The viewer's Minibar showing the current leader, the timer and award results](screenshots/sharing-minibar.gif)

#### 4. Browse the history
The **History** tab shows the awards the loot master is sharing, and changes such as a deleted award carry over. Hover over an award to see its roll details. A thin loading line appears while a long history is still arriving.

What is shared:
- The loot master's current raid record, in full.
- Outside a raid record and a raid instance, loot awards from the last 12 hours.
- In test mode, simulated awards only.

**Shared history**

![The viewer's History tab matching the loot master's, including an award being deleted](screenshots/sharing-history.gif)

#### 5. Check standings and rules
**Standings** shows the current +1 counts, and **Rules** shows the loot rules and Discord link, which viewers can select and copy.

**Standings staying in step**

![Plus-one counts changing and resetting on the viewer's Standings tab](screenshots/sharing-standings.gif)

#### If something is missing
- **Yellow light:** check that both players are in the same group, Master Loot is on, and both have **Sharing** on. Connecting can take up to 30 seconds.
- **Connection lost:** the viewer has not heard from the loot master for 45 seconds.
- **Still not working:** type `/ezml sync` on both characters to see what was last sent and received.
- Viewers keep no saved copy. The shared view is cleared when they leave the group or the loot master turns sharing off.
- A loot master who reloads or relogs outside the raid instance stops sharing that raid's history until its record is active again.
- Addon messages during boss fights have not been tested; the game may delay them.

### Rules and settings

#### Rules tab
**Announce your loot rules and Discord**

![Rules tab with loot rules and Discord cards and their Announce buttons](screenshots/rules.png)

#### Settings window
Settings are grouped into four categories:

- **Looting:** bank character, disenchanter, award confirmation, and when the window opens and closes.
- **Rolls:** roll timer and MS>OS+1.
- **Group:** master looter, loot threshold and sharing.
- **Display:** window size, the Minibar and how long its cards stay, and how many recent loot entries are shown.

![The Settings window showing the Looting, Rolls and Group sections](screenshots/settings.png)

## Installation
1. Extract the `EZMasterLoot` folder into your Forever client's `Interface/AddOns/` directory.
2. Enable EZMasterLoot on the character-select AddOns screen. Enable out-of-date addons if the client flags it.
3. Log in and type `/ezml`.

This is a fresh addon and does not import settings or history from the previous addon. `/ezmasterloot` is also available.

## Getting started
Left-click the minimap button to open EZMasterLoot. Right-click it to switch between test and live modes.

| Command | What it does |
|---|---|
| `/ezml` or `/ezmasterloot` | Open the window |
| `/ezml test` | Try simulated loot; nothing real is moved |
| `/ezml live` | Go back to real loot |
| `/ezml demo` | Play sample activity on the Minibar; type it again to stop |
| `/ezml history` | Open History |
| `/ezml settings` | Open Settings |
| `/ezml sync` | Check what sharing last sent and received |
| `/ezml lootdebug` | Show the loot method and recent loot events |

**Looting for real**
- Be the master looter and open a corpse. You don't need it targeted.
- The window opens by itself and closes when you finish looting. Both can be turned off in Settings.
- Turn off auto-loot in other addons, or they may empty the corpse first.
- Opening real loot switches test mode off.

**Testing**
- Roll on either Fiery Core and use GIVE on two players to try duplicate awards.
- Turn test mode off and on to bring awarded items back (clear rolls first).
- Test counts are temporary and never mix with saved ones.
- The demo needs **Minibar** on and no tracked rolls. It sends no chat and saves nothing.

**Window size:** drag the bottom-right corner to change the height, or use **Window Size** in Settings (65–150%). Size and position are remembered.

## Using EZMasterLoot

### Loot and rolls
**Run a roll**
1. Click an item, then **Roll MS / OS**.
2. Players type `/roll 100` for main spec or `/roll 99` for off spec.
3. Click GIVE (the hand icon) beside the winner.

**Who wins**
- MS always beats OS.
- MS: lowest +1 count first, then highest roll.
- OS: highest roll.
- Only each player's first roll counts. Remove it with the trash icon to let them roll again.

**Timer and announcements**
- The item and roll commands are announced, and a timer starts (10 seconds by default).
- In a raid, raid chat gets a countdown every 5 seconds and the result is a raid warning. Otherwise party or say is used.
- Late rolls are ignored. Ties are announced for a reroll.
- Nothing is awarded automatically.
- Click **Roll MS / OS** again to restart, as long as no copy has been handed out.

**Awarding**
- GIVE, BANK and DE ask you to confirm. Turn off **Confirm Awards** for one-click awards. This doesn't affect Blizzard's **Assign Loot**.
- Identical drops from the same corpse can share one roll. Winners show **WON**, and you give the next copy to someone else.
- **Assign Loot** counts toward a matching roll. Only MS rollers get +1. It can't stop you picking a previous winner, but you'll get a warning.
- An untracked BANK or DE shows **Award requested** on the Minibar until you verify it in game.

**Good to know**
- Rolls keep running if you select another item or close the loot.
- Reopening the corpse reconnects its rolls. If the addon can't tell which item is which, select it and use **ATTACH ROLL**, then **CONFIRM ATTACH**.
- Clear or hand out rolls before switching test/live mode.
- Rolls are lost on `/reload`.
- Shift-click an item with chat open to link it.

### MS>OS+1 tracking
On by default. Only main spec awards add +1; OS, BANK and DE don't.

**Standings tab**
- **- / +** changes a count (never below 0).
- **⋮** resets one player to 0, or removes them.
- The icons by the heading reset every count, or clear the whole list.
- Loot history is never deleted by these.

Each raid has its own counts. Outside a raid, the heading says **Global**.

**Turned off:** MS still beats OS, but the highest roll wins. Existing counts are kept. Finish or clear active rolls before changing this.

### Loot rules and Discord
- Type your loot rules and Discord link on the **Rules** tab. They save automatically.
- **ANNOUNCE** sends either one to raid chat. You must be in a raid; test mode only previews it.
- Each must fit in one message (255 bytes).
- Chat messages from the addon start with `[EZ Loot]`, unless that would push them past the limit.

### Raid records and history

**Raid records**
- Entering a raid creates a record automatically. The same lockout resumes it; a new lockout starts another.
- If the addon isn't sure, it shows **Not recording yet**. Choose **CONTINUE** or **START NEW**, or open another record and choose **USE**.
- Until you choose, addon rolls and BANK/DE are blocked, and Blizzard assignments are saved as unsorted loot.
- Records keep the group members seen during the raid. This isn't a reliable attendance log.

**History tab**
- Raids are grouped by raid week (reset is Tuesday 7am Pacific).
- **Global** combines every raid with unsorted loot (awards not in any raid).
- Recent awards appear at the top. Set how many (1–200, default 3) in Settings.
- Search by item or player.
- Hover over an award for its date, method and rolls.

**Deleting**
- Trash icons delete a player, item, award or inactive raid after you confirm.
- Deleting a raid also removes its standings. Deleting awards doesn't change +1 counts.
- Deleting from **Global** removes the award from its raid too. The trash icon on the Global card only clears unsorted loot.
- Nothing is removed unless you delete it.

### Settings and controls
- Open Settings with the gear icon. Changes save automatically.
- In text fields, Enter saves and Escape discards.
- Group leaders can pick the master looter (outside combat and test mode). Check the game's loot setting afterward.
- Escape closes pop-ups first, then the main window. The Minibar stays open.

## Important limitations
- **One roll timer at a time.** `/roll` doesn't say which item it's for.
- **English client.** Roll detection depends on the English roll message.
- **Game rules still apply.** The winner must be on Blizzard's master-loot candidate list.
- **Game restrictions.** Chat or loot actions may be blocked at times, such as in combat. Use Blizzard's loot window if so.
- **Raid warnings** need raid leader or assistant; otherwise raid chat is used.
- **Check your awards.** The game doesn't report who received an item. If an award fails, history and +1 aren't updated.
- **BANK and DE** are recorded when you click, before the game confirms them.
- **Check the active raid record,** especially in a new group. Lockouts can't identify the exact group.
- **Local records.** History and +1 counts are saved on your character. [Loot sharing](#loot-sharing) only lets others view them.
- **Names** are matched without realm names.
- **Needs in-game testing** on your client.

## Credits
Trash icon adapted from [Feather Icons](https://feathericons.com/) by Cole Bemis ([MIT license](media/FEATHER-LICENSE.txt)).
Megaphone, reset, and give icons adapted from [Lucide](https://lucide.dev/) ([ISC license](media/LUCIDE-LICENSE.txt)). Discord fallback icon adapted from [Simple Icons](https://simpleicons.org/) ([CC0 1.0](https://github.com/simple-icons/simple-icons/blob/develop/LICENSE.md)); Discord is a trademark of Discord Inc.

## Developer testing
Run `lua tests\run.lua` from the addon directory with Lua 5.1, or run an individual suite such as `lua tests\minibar_test.lua`. The feature suites use isolated WoW mocks in `tests\support`. Use an actual Lua 5.1 runtime to catch compiler limits such as the 60-upvalue limit. The tests do not replace in-game testing.
