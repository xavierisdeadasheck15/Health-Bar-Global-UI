# Health-Bar-Global-UI

This script use to show only the healthbar of the player's character and Rig Character, and this script does not use for cheating or exploit, it is rather show how much health the Player / Rig has

An overhead health overlay for Roblox. It draws a small bar above a character's head showing the health **number** and **percentage**, e.g. `87 | 72%`.

---

## What it looks like

```
        +25            <- green popup when health goes UP
   ┌──────────────────┐
   │███████████████   │  <- bar shrinks / grows with health
   │    87 | 72%      │  <- number | percentage
   └──────────────────┘
```

Bar colour by percentage:

| Colour | Range |
|---|---|
| Green | above 50% |
| Yellow | above 25% |
| Red | 25% or below |

Extras:

- **`+25`** (green popup) whenever health **increases**
- **`MAX +100`** (blue popup) when **MaxHealth** is raised
- MaxHealth `100 -> 200` while health stays `100` reads **`100 | 50%`** instantly

---

## Which file do I run?

| File | What it is | Use it? |
|---|---|---|
| **`MainSource.lua`** | The menu + **both** modes in one file | **Yes - this is the one** |
| `Separate/HealthOverheadPlayerUI.lua` | Player mode on its own | Optional |
| `Separate/HealthOverheadRigUI.lua` | Rig / NPC mode on its own | Optional |
| `Old Combined/HealthOverheadUI.client.lua` | Older version, kept for reference | No |

**`MainSource.lua` is the only file you need.** It is self-contained, so one download gives you both modes.

`MainSource.lua` shows a menu on your screen where you pick:

1. **Player Health** - a bar above every player's head, including yours
2. **Rig / NPC Health** - a bar above every NPC / rig that has a `Humanoid`

> Do not run `MainSource.lua` and a file from `Separate/` at the same time - you would get two bars stacked on each character. Pick one approach.

---

## Tutorial 1 - Using it in Roblox Studio

Best if you just want to see it working or test it in your own place.

1. Open your place in **Roblox Studio**.
2. Open **View > Command Bar** (or press the command bar toggle in the View tab).
3. Open `MainSource.lua`, select all of it, and copy it.
4. Paste it into the **Command Bar** and press Enter.
5. The **HEALTH DETECTOR** menu appears in the middle of your screen.
6. Click **Player Health** or **Rig / NPC Health**.
7. Press **Play** (F5) and the bars appear above each character's head.

**To make it permanent** (stays after you restart Studio):

1. In **Explorer**, go to `StarterPlayer > StarterPlayerScripts`.
2. Insert a **LocalScript** there.
3. Paste the contents of `MainSource.lua` into it and save.

Because it is a LocalScript, the UI exists only on your machine - nobody else in the game sees it.

---

## Tutorial 2 - Using it with the Loadstring loader

`Loadstring.lua` downloads `MainSource.lua` from this repository and runs it, so you do not have to paste the code every time.

**Important:** `loadstring` and `game:HttpGet` **do not exist in a normal Roblox game** - they are not part of the Roblox client at all. They are only provided by third-party script executors. So:

- This loader **only works in a script executor** that provides both `loadstring` and `HttpGet`.
- It **will not** work as a LocalScript or Script in Studio. For Studio, use Tutorial 1.

### Steps

1. Copy the contents of `Loadstring.lua`.
2. Paste it into your script executor and run it.
3. `MainSource.lua` downloads from this repo and the menu appears.
4. Pick a mode. Done.

The URL is already set in the file:

```
https://raw.githubusercontent.com/xavierisdeadasheck15/Health-Bar-Global-UI/main/MainSource.lua
```

If you fork this repo, change that line to your own raw URL. Rules:

- It must be the **raw** link, not the normal github.com page.
- Format: `https://raw.githubusercontent.com/<user>/<repo>/<branch>/MainSource.lua`

### Optional: pin to a commit (safer)

Point the URL at a commit hash instead of `main` so the code cannot change under you:

```
https://raw.githubusercontent.com/xavierisdeadasheck15/Health-Bar-Global-UI/<commit-hash>/MainSource.lua
```

---

## Using the menu

| Action | Result |
|---|---|
| Click **Player Health** | Bars appear above every player |
| Click **Rig / NPC Health** | Bars appear above every rig / NPC |
| Click the **active** mode again | Turns it off and removes every bar |
| Click the other mode | Switches modes cleanly |
| Press **Right Ctrl** | Hide / show the menu |

Switching modes tears the previous mode down first, so bars are never left behind or duplicated.

---

## Troubleshooting

**"SOURCE_URL has not been set yet"**
The placeholder URL is still in `Loadstring.lua`. Replace it with a real raw URL.

**"`loadstring` is not available here"**
You are running it somewhere without executor functions. Either use an executor, or use Tutorial 1 instead.

**"Download failed"**
Check your internet connection, and confirm the URL is the **raw** link and the repo is public.

**"The download returned no data"**
You probably used the `github.com/.../blob/...` page URL. Use the `raw.githubusercontent.com` link.

**Menu does not appear**
Your executor may have run it before the game finished loading. Run it again once you are in-game.

**No bars above NPCs**
Only rigs with a **Humanoid** are detected, and a rig needs a **Head** part. Headless custom models are skipped after 10 seconds rather than hanging.

**Bars double up on players**
You are running both `MainSource.lua` and a file from `Separate/`. Use only one.

**Nothing shows in Studio**
Make sure it is in `StarterPlayerScripts` as a **LocalScript**, so it runs on the client.

---

## Notes

- This is a **visual measurement tool**. It only reads health values the client is already allowed to see and draws them on your screen. It does not modify the game or another player, fires no RemoteEvents, and sends no data anywhere.
- Because it is client-side, the bars are visible only to you.
- Rig mode skips player characters on purpose, since the engine represents both as a `Model` + `Humanoid`.
- Rig mode scans Workspace descendants, so NPCs inside folders are found and newly spawned NPCs are picked up automatically.
- Player bars are rebuilt automatically after a respawn.

## WARNING

- Even if this script does not contain exploit or cheat, you will still get **flagged by roblox's moderator** and get you a warning, and using it very often lead to being **suspended**, worse, **Permanent ban**, so be careful where you using it unless you know the risk

## Settings

All tunable values are at the top of `MainSource.lua` in the `CONFIG` table:

| Setting | Default | Meaning |
|---|---|---|
| `MAX_DISTANCE` | `160` | How far away the bar is still visible (studs) |
| `HEIGHT_OFFSET` | `1.6` | How high above the head the bar floats |
| `BAR_SIZE` | `150, 14` | Bar size in pixels |
| `HEAL_TWEEN_TIME` | `0.35` | Fill animation duration (seconds) |
| `HEAL_FLASH_TIME` | `0.5` | How long the flash / popup lasts |
| `COLOR_HIGH` / `COLOR_MED` / `COLOR_LOW` | green / yellow / red | Percentage colours |
| `RIG_WAIT_TIME` | `10` | Seconds to wait for a rig's Head before skipping |
