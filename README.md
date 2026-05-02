# Black Market Simulator — Version 1

A Roblox Luau game where players build a criminal empire by smuggling goods,
avoiding police, and upgrading their hideout.

---

## Folder Structure

```
src/
├── ReplicatedStorage/
│   ├── Remotes/               ← RemoteEvents & RemoteFunctions (auto-created at runtime)
│   └── Modules/
│       ├── InventoryModule    ← Per-player item storage
│       ├── PriceModule        ← Dynamic buy/sell pricing with supply decay
│       └── UpgradeModule      ← Hideout upgrade levels and effects
│
├── ServerScriptService/
│   ├── PlayerDataScript       ← Leaderstats, module init, remote setup
│   ├── BuySellScript          ← Buy/Sell NPC ProximityPrompts + RemoteEvent handlers
│   ├── PoliceScript           ← Patrol AI, detection, chase, bust logic
│   └── HideoutScript          ← Safe zone, upgrade station prompts
│
└── StarterPlayerScripts/
    └── HUDScript              ← LocalScript: inventory + price HUD
```

---

## Roblox Studio Setup

### 1 — Import Scripts

Place each script in its designated location:

| File | Roblox location | Type |
|------|----------------|------|
| `InventoryModule.lua` | `ReplicatedStorage/Modules/InventoryModule` | ModuleScript |
| `PriceModule.lua` | `ReplicatedStorage/Modules/PriceModule` | ModuleScript |
| `UpgradeModule.lua` | `ReplicatedStorage/Modules/UpgradeModule` | ModuleScript |
| `PlayerDataScript.lua` | `ServerScriptService/PlayerDataScript` | Script |
| `BuySellScript.lua` | `ServerScriptService/BuySellScript` | Script |
| `PoliceScript.lua` | `ServerScriptService/PoliceScript` | Script |
| `HideoutScript.lua` | `ServerScriptService/HideoutScript` | Script |
| `HUDScript.lua` | `StarterPlayerScripts/HUDScript` | LocalScript |

> Tip: Use **Rojo** (`rojo serve`) to sync this folder directly into Roblox Studio
> without manual copy-paste.

### 2 — Workspace Layout

Create the following hierarchy in the **Workspace** tab:

```
Workspace/
├── NPCs/                      ← Folder
│   ├── BuyNPC                 ← Model with a Part as PrimaryPart, a Humanoid, and HumanoidRootPart
│   ├── SellNPC                ← Same structure as BuyNPC
│   └── Police1                ← Model (name MUST start with "Police") + Humanoid + HumanoidRootPart
│
├── PoliceWaypoints/           ← Folder
│   ├── Waypoint1              ← Part (Anchored, can make invisible)
│   ├── Waypoint2
│   └── Waypoint3              ← Add as many as you like; police cycle through them in name order
│
├── Hideouts/                  ← Folder
│   └── MyHideout/             ← Model
│       ├── HideoutZone        ← Part (Anchored, CanCollide = false, Transparency = 0.8)
│       │                         Size this to cover the safe area
│       └── UpgradeStation     ← Part or Model — upgrade prompts are auto-created on it
│
└── SpawnLocation              ← Default spawn (used when a player is busted)
```

### 3 — How It Works

#### Leaderstats
Every player gets **Cash** (starts at $1 000), **Reputation**, and **WantedLevel**
in their `leaderstats` folder. These appear on the in-game leaderboard automatically.

#### Buying Items
Walk up to `BuyNPC` and interact with the ProximityPrompts that appear — one per
item. Each prompt deducts Cash and adds the item to your inventory.

| Item | Buy price | Base sell price |
|------|-----------|----------------|
| FakeID | $150 | $250 |
| StolenTech | $400 | $650 |
| RareMedicine | $700 | $1 100 |

#### Selling Items
Walk up to `SellNPC`. Sell prompts appear per item. Selling:
- Adds Cash (at the current dynamic sell price)
- Adds +1 Reputation per item
- Increases market supply → lowers future sell prices for that item

#### Dynamic Pricing
Supply rises every time players sell. Every 30 seconds, supply decays by 1 unit.
The sell floor is 50 % of the base price.

#### Police
- Police patrol between `PoliceWaypoints` in order.
- Every 3 seconds they scan within **25 studs** for players carrying illegal items.
- Each detection tick raises the player's **WantedLevel** by 1.
- At **WantedLevel 5** the police actively chase the player.
- Catching the player (within 5 studs): confiscates all illegal items, charges a
  **$200 fine per item**, resets WantedLevel to 0, and teleports the player to spawn.
- WantedLevel decays by 1 every 20 seconds while not being detected.
- The **Security** hideout upgrade reduces detection probability.

#### Hideout
- Any player inside a `HideoutZone` part is safe: WantedLevel is reset to 0 and
  police will not bust them there.
- Walk up to the `UpgradeStation` to purchase upgrades:

| Upgrade | Effect | Base cost | Max level |
|---------|--------|-----------|-----------|
| Storage | +10 max item slots per level | $500 | 5 |
| Security | −10 % police detection chance per level | $750 | 5 |
| WorkerSpeed | −8 s worker task interval per level | $600 | 5 |

---

## Version 2 Ideas (not yet built)
- Persistent DataStore saving (Cash, Reputation, upgrades)
- Custom GUI menus for buy/sell/upgrade
- Worker NPCs that auto-generate income
- Vehicles with cargo capacity
- Multiple police tiers (patrol car, detective)
- Territory control and rival gang NPCs
- Daily missions and wanted poster system
