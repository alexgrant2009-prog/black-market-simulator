# Black Market Simulator

A Roblox Luau game where you start as a small-time smuggler and build a hidden
criminal empire: buy goods from shady dealers, smuggle them across the city,
dodge police, sell where prices are highest, and upgrade your operation.

**The loop:** buy → smuggle → avoid police → sell high → earn cash & rep →
upgrade hideout, crew, vehicles, gear → repeat with bigger risks and rewards.

---

## Quick Start (zero setup)

The game **builds its own city** on server start — no manual map work needed.

### Option A — Rojo (recommended)
1. Install [Rojo](https://rojo.space) and the Rojo plugin in Roblox Studio.
2. From the repo root run `rojo serve`, then connect from Studio.
3. Press **Play**. The map, NPCs, dealers, and hideout generate automatically.

### Option B — Manual import
Copy each file into Studio at its location (script types matter):

| File | Roblox location | Type |
|------|----------------|------|
| `src/ReplicatedStorage/Modules/*.lua` | `ReplicatedStorage/Modules/<Name>` | ModuleScript |
| `src/ServerScriptService/*.server.lua` | `ServerScriptService/<Name>` | Script |
| `src/StarterPlayerScripts/HUDScript.client.lua` | `StarterPlayer/StarterPlayerScripts/HUDScript` | LocalScript |

> Strip the `.server`/`.client` suffix from instance names — e.g.
> `PoliceScript.server.lua` becomes a Script named `PoliceScript`.

Enable **Studio Access to API Services** in Game Settings → Security if you
want saving and global leaderboards to work in Studio testing.

---

## The City

`MapBuilderScript` generates everything at runtime:

| Place | What's there |
|-------|-------------|
| **The Slums** (SW) | Your spawn, your hideout, starter dealer, 90%-rate fence |
| **The Docks** (NW) | Hot-goods dealer, 100% fence, gear shop, harbor, tunnel exit |
| **Warehouse Row** (NE) | Elite dealer, 105% fence (25 rep), stealable crates |
| **Downtown** (center) | 115% fence (75 rep), checkpoints, most patrols |
| **Gold Heights** (SE) | 135%-rate elite buyers (150 rep) |
| **Police Station** (E) | Where you wake up when busted — jail included |

Buildings have climbable trusses for rooftop escapes. The roads carry police
patrols, undercover "civilians", and checkpoint gates.

> Want your own map? Set the Workspace attribute `BMS_SkipMapBuilder = true`
> and build the standard folders yourself (`NPCs`, `Dealers`, `Districts`,
> `Hideouts`, `PoliceWaypoints`, `Checkpoints`, `Crates`).

## Contraband

| Item | Buy | Base sell | Risk | Rep needed |
|------|-----|-----------|------|------------|
| Fake ID | $150 | $250 | 1 | 0 |
| Counterfeit Goods | $250 | $420 | 1 | 10 |
| Stolen Tech | $400 | $650 | 2 | 25 |
| Rare Medicine | $700 | $1,100 | 2 | 50 |
| Encrypted Drives | $1,200 | $2,000 | 3 | 100 |
| Luxury Watches | $2,000 | $3,400 | 4 | 200 |

**Dynamic economy:** selling floods the market and drops prices (recovering
over time); demand and district rates push them around; and random **market
events** hit every few minutes — Police Lockdown, Supply Shortage, Rich
Buyers, Warehouse Raid, Black Market Crash — each shifting prices (and
sometimes police pressure) for 90 seconds.

## Wanted System

Carrying contraband near patrols raises your wanted level. Risky cargo,
crate thefts, and checkpoint hits raise it faster. Each level escalates:

| ★ | Effect |
|---|--------|
| 1 | Police notice you |
| 2 | Reinforcement patrols spawn |
| 3 | Checkpoints go active |
| 4 | Police chase you |
| 5 | **City lockdown** — every unit converges; hiding too long triggers a raid |

**Busted:** carried goods confiscated, $200 fine per item, −5 rep, and a
15-second stint in jail. Vault goods are safe from busts (but raids take 25%).
Wanted decays over time — faster with a Hacker on payroll, much faster laying
low at the hideout. Undercover cops wander the city: linger near one while
carrying and they'll blow their cover and join the chase.

## Hideout Upgrades

Bought at the upgrade station; the hideout visibly grows with each one.

| Upgrade | Effect |
|---------|--------|
| Storage Room (5) | +10 carry slots per level |
| Vault (5) | +10 raid-safe stash slots per level |
| Security Cameras (3) | −20% raid chance per level |
| Worker Room (3) | +1 worker slot per level |
| Garage (3) | Unlocks bigger vehicle tiers |
| Crafting Table | Enables the Producer worker |
| Secret Tunnel | Escape hatch: hideout → the Docks |
| Disguise Station | −30% police detection |

## Workers

Hired at the worker board (needs Worker Room slots):

| Worker | Cost | Rep | Does |
|--------|------|-----|------|
| Scout | $1,500 | 20 | Warns when patrols close in |
| Courier | $2,000 | 30 | Auto-sells a vault item every 45s |
| Guard | $2,500 | 60 | Blocks hideout raids |
| Producer | $3,000 | 80 | Crafts goods into your vault |
| Hacker | $4,000 | 120 | Wanted decays 2× faster |
| Negotiator | $5,000 | 150 | +10% on every sale |

## Vehicles

Bought and deployed at the garage pad. Speed vs. cargo vs. how suspicious
you look:

| Vehicle | Cost | Speed | +Carry | Suspicion | Needs |
|---------|------|-------|--------|-----------|-------|
| Bicycle | $500 | 24 | 5 | 0.9× | Garage 1 |
| Motorcycle | $3,000 | 32 | 5 | 1.2× | Garage 1, 40 rep |
| Van | $5,000 | 22 | 25 | 1.1× | Garage 2, 75 rep |
| Speedboat | $10,000 | 34 | 20 | 0.8× | Garage 2, 150 rep |
| Armored Truck | $15,000 | 20 | 40 | 1.5× | Garage 3, 250 rep |
| Helicopter | $50,000 | 50 | 15 | 0.6× | Garage 3, 400 rep |

## Gear

From the gear shop at the Docks: Smoke Bomb (press **G**: drop a chase, −2
wanted), Fake License (50% checkpoint pass), Lockpick (crack warehouse
crates), Disguise (−25% detection), Police Scanner (patrol distance on HUD),
Hidden Backpack (+10 carry, −20% detection), GPS Jammer (police chase 20%
slower).

## Missions

A six-job chain from the mission board: First Run → Clean Getaway → The
Warehouse Job → High Society → The Big Shipment → Untouchable. Each pays
cash + reputation.

## Competition & Persistence

- Cash, rep, inventory, vault, upgrades, workers, vehicles, gear, and mission
  progress **save automatically** (DataStore, autosave every 2 min).
- Global **leaderboards** (richest player, top reputation) across servers —
  press **L** in game.

---

## Code Layout

```
src/
├── ReplicatedStorage/Modules/      ← shared state & logic (ModuleScripts)
│   ├── GameConfig                  ← every tunable in one place
│   ├── InventoryModule             ← carried + vault storage
│   ├── PriceModule                 ← dynamic economy & market events
│   ├── UpgradeModule               ← hideout upgrades & effects
│   ├── WorkerModule / VehicleModule / GearModule / MissionModule
│   └── WorldUtil                   ← zone queries (hideout, districts)
│
├── ServerScriptService/            ← server systems (Scripts)
│   ├── MapBuilderScript            ← procedural city generation
│   ├── PlayerDataScript            ← leaderstats, remotes, DataStore saves
│   ├── BuySellScript               ← dealers, fences, gear shop, crate theft
│   ├── PoliceScript                ← patrols, wanted tiers, chases, busts,
│   │                                 checkpoints, undercover, raids, jail
│   ├── HideoutScript               ← upgrades, vault, tunnel, base visuals
│   ├── WorkerScript / VehicleScript / MissionScript
│   ├── EconomyScript               ← random market events
│   └── LeaderboardScript           ← global OrderedDataStore boards
│
└── StarterPlayerScripts/
    └── HUDScript                   ← full HUD (LocalScript)
```

## Testing

The game-logic modules run outside Roblox. With the
[Luau CLI](https://github.com/luau-lang/luau/releases) on your PATH:

```
tests/run_tests.sh
```

This exercises the economy, inventory/vault, upgrades, workers, vehicles,
gear, missions, and save/load round-trips (46 assertions).

## Roadmap Ideas
- Player-vs-player roles: police players, informants, market bosses
- Territory control and smuggling races
- Drivable physics vehicles (current ones are speed/cargo loadouts)
- Fair monetization: hideout cosmetics, vehicle skins, worker outfits, VIP
  lounge, bonus daily missions — no pay-to-win
