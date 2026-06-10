-- GameConfig
-- Place as ModuleScript inside ReplicatedStorage/Modules
-- Single source of truth for every tunable in the game: items, districts,
-- upgrades, workers, vehicles, gear, market events, missions, and police.

local GameConfig = {}

GameConfig.STARTING_CASH = 1000

-- ── Items ─────────────────────────────────────────────────────────────────────
-- risk:    1–5, drives wanted gain and reputation reward per sale
-- demand:  baseline demand multiplier on the sell price
-- repRequired: reputation needed before dealers will sell it to you
GameConfig.Items = {
	FakeID           = { displayName = "Fake ID",           buy = 150,  sell = 250,  risk = 1, demand = 1.0, repRequired = 0   },
	CounterfeitGoods = { displayName = "Counterfeit Goods", buy = 250,  sell = 420,  risk = 1, demand = 1.1, repRequired = 10  },
	StolenTech       = { displayName = "Stolen Tech",       buy = 400,  sell = 650,  risk = 2, demand = 1.0, repRequired = 25  },
	RareMedicine     = { displayName = "Rare Medicine",     buy = 700,  sell = 1100, risk = 2, demand = 1.2, repRequired = 50  },
	EncryptedDrives  = { displayName = "Encrypted Drives",  buy = 1200, sell = 2000, risk = 3, demand = 0.9, repRequired = 100 },
	LuxuryWatches    = { displayName = "Luxury Watches",    buy = 2000, sell = 3400, risk = 4, demand = 1.0, repRequired = 200 },
}

GameConfig.ItemOrder = {
	"FakeID", "CounterfeitGoods", "StolenTech",
	"RareMedicine", "EncryptedDrives", "LuxuryWatches",
}

-- ── Districts ─────────────────────────────────────────────────────────────────
-- sellMultiplier: how much fences in this district pay relative to base price.
-- repRequired:    reputation needed to trade with this district's fence.
GameConfig.Districts = {
	Slums        = { displayName = "The Slums",      sellMultiplier = 0.90, repRequired = 0   },
	Docks        = { displayName = "The Docks",      sellMultiplier = 1.00, repRequired = 0   },
	Warehouse    = { displayName = "Warehouse Row",  sellMultiplier = 1.05, repRequired = 25  },
	Downtown     = { displayName = "Downtown",       sellMultiplier = 1.15, repRequired = 75  },
	RichDistrict = { displayName = "Gold Heights",   sellMultiplier = 1.35, repRequired = 150 },
}

-- ── Hideout upgrades ──────────────────────────────────────────────────────────
GameConfig.Upgrades = {
	Storage         = { displayName = "Storage Room",     baseCost = 500,   costMultiplier = 1.8, maxLevel = 5, desc = "+10 carry slots per level" },
	Cameras         = { displayName = "Security Cameras", baseCost = 750,   costMultiplier = 2.0, maxLevel = 3, desc = "-20% hideout raid chance per level" },
	SecretTunnel    = { displayName = "Secret Tunnel",    baseCost = 4000,  costMultiplier = 1.0, maxLevel = 1, desc = "Escape route from hideout to the Docks" },
	WorkerRoom      = { displayName = "Worker Room",      baseCost = 2000,  costMultiplier = 2.2, maxLevel = 3, desc = "+1 worker slot per level" },
	CraftingTable   = { displayName = "Crafting Table",   baseCost = 3000,  costMultiplier = 1.0, maxLevel = 1, desc = "Lets a Producer worker craft goods" },
	Garage          = { displayName = "Garage",           baseCost = 2500,  costMultiplier = 2.5, maxLevel = 3, desc = "Unlocks bigger vehicle tiers" },
	Vault           = { displayName = "Vault",            baseCost = 1500,  costMultiplier = 1.9, maxLevel = 5, desc = "+10 raid-safe vault slots per level" },
	DisguiseStation = { displayName = "Disguise Station", baseCost = 5000,  costMultiplier = 1.0, maxLevel = 1, desc = "-30% police detection chance" },
}

GameConfig.UpgradeOrder = {
	"Storage", "Vault", "Cameras", "WorkerRoom",
	"Garage", "CraftingTable", "SecretTunnel", "DisguiseStation",
}

GameConfig.BASE_CARRY_SLOTS    = 20
GameConfig.CARRY_PER_STORAGE   = 10
GameConfig.VAULT_PER_LEVEL     = 10

-- ── Workers ───────────────────────────────────────────────────────────────────
GameConfig.Workers = {
	Courier    = { displayName = "Courier",    cost = 2000, repRequired = 30,  desc = "Auto-sells one vault item every 45s" },
	Scout      = { displayName = "Scout",      cost = 1500, repRequired = 20,  desc = "Warns you when police get close" },
	Guard      = { displayName = "Guard",      cost = 2500, repRequired = 60,  desc = "Blocks police raids on your hideout" },
	Producer   = { displayName = "Producer",   cost = 3000, repRequired = 80,  desc = "Crafts goods into your vault (needs Crafting Table)" },
	Hacker     = { displayName = "Hacker",     cost = 4000, repRequired = 120, desc = "Wanted level decays twice as fast" },
	Negotiator = { displayName = "Negotiator", cost = 5000, repRequired = 150, desc = "+10% on every sale" },
}

GameConfig.WorkerOrder = { "Scout", "Courier", "Guard", "Producer", "Hacker", "Negotiator" }

GameConfig.COURIER_INTERVAL  = 45  -- seconds between courier auto-sales
GameConfig.PRODUCER_INTERVAL = 60  -- seconds between producer crafts
GameConfig.PRODUCER_ITEM     = "CounterfeitGoods"

-- ── Vehicles ──────────────────────────────────────────────────────────────────
-- speed:       player's WalkSpeed while the vehicle is deployed (base run = 16)
-- carryBonus:  extra carry slots while deployed
-- suspicion:   multiplier on police detection chance (van blends in, bike is slow & ignored)
-- garageLevel: Garage upgrade level required to buy
GameConfig.Vehicles = {
	Bicycle      = { displayName = "Bicycle",       cost = 500,   speed = 24, carryBonus = 5,  suspicion = 0.90, garageLevel = 1, repRequired = 0   },
	Motorcycle   = { displayName = "Motorcycle",    cost = 3000,  speed = 32, carryBonus = 5,  suspicion = 1.20, garageLevel = 1, repRequired = 40  },
	Van          = { displayName = "Van",           cost = 5000,  speed = 22, carryBonus = 25, suspicion = 1.10, garageLevel = 2, repRequired = 75  },
	Boat         = { displayName = "Speedboat",     cost = 10000, speed = 34, carryBonus = 20, suspicion = 0.80, garageLevel = 2, repRequired = 150 },
	ArmoredTruck = { displayName = "Armored Truck", cost = 15000, speed = 20, carryBonus = 40, suspicion = 1.50, garageLevel = 3, repRequired = 250 },
	Helicopter   = { displayName = "Helicopter",    cost = 50000, speed = 50, carryBonus = 15, suspicion = 0.60, garageLevel = 3, repRequired = 400 },
}

GameConfig.VehicleOrder = { "Bicycle", "Motorcycle", "Van", "Boat", "ArmoredTruck", "Helicopter" }

-- ── Gear ──────────────────────────────────────────────────────────────────────
-- consumable gear stacks and is used up; passive gear is owned once.
GameConfig.Gear = {
	Disguise       = { displayName = "Disguise",        cost = 1500, repRequired = 20, consumable = false, desc = "-25% police detection chance" },
	FakeLicense    = { displayName = "Fake License",    cost = 1000, repRequired = 10, consumable = false, desc = "50% chance to pass checkpoints clean" },
	PoliceScanner  = { displayName = "Police Scanner",  cost = 2000, repRequired = 30, consumable = false, desc = "Shows nearest patrol distance on your HUD" },
	SmokeBomb      = { displayName = "Smoke Bomb",      cost = 800,  repRequired = 0,  consumable = true,  desc = "Press G: drop a chase and -2 wanted" },
	Lockpick       = { displayName = "Lockpick",        cost = 1200, repRequired = 25, consumable = true,  desc = "Crack a warehouse crate for free goods" },
	GPSJammer      = { displayName = "GPS Jammer",      cost = 3500, repRequired = 60, consumable = false, desc = "Police chase you 20% slower" },
	HiddenBackpack = { displayName = "Hidden Backpack", cost = 2500, repRequired = 40, consumable = false, desc = "+10 carry slots, -20% detection" },
}

GameConfig.GearOrder = {
	"SmokeBomb", "FakeLicense", "Lockpick", "Disguise",
	"PoliceScanner", "HiddenBackpack", "GPSJammer",
}

-- ── Police ────────────────────────────────────────────────────────────────────
GameConfig.Police = {
	DETECT_RADIUS         = 25,   -- studs: passive detection range
	CATCH_RADIUS          = 5,    -- studs: close enough to bust
	DETECT_TICK           = 2,    -- seconds between detection sweeps
	PATROL_SPEED          = 14,
	CHASE_SPEED           = 20,
	LOCKDOWN_SPEED_BONUS  = 4,    -- added to chase speed during a level-5 lockdown
	CHASE_WANTED_LEVEL    = 4,    -- wanted level at which police actively chase
	LOCKDOWN_WANTED_LEVEL = 5,    -- wanted level at which every unit converges
	EXTRA_PATROL_LEVEL    = 2,    -- wanted level that spawns reinforcement patrols
	CHECKPOINT_LEVEL      = 3,    -- wanted level at which checkpoints go active
	MAX_EXTRA_PATROLS     = 2,
	WANTED_DECAY_INTERVAL = 20,   -- seconds per point of passive decay
	HIDEOUT_DECAY_INTERVAL= 5,    -- much faster decay while laying low at the hideout
	FINE_PER_ITEM         = 200,
	REP_LOSS_ON_BUST      = 5,
	JAIL_TIME             = 15,   -- seconds locked up after a bust
	CHECKPOINT_RADIUS     = 12,   -- studs around a checkpoint that count as "passing it"
	UNDERCOVER_RADIUS     = 12,   -- studs an undercover officer needs to make you
	RAID_DELAY            = 10,   -- seconds hiding at wanted 5 before a raid triggers
	RAID_VAULT_LOSS       = 0.25, -- fraction of vault goods lost in a successful raid
}

-- ── Market events ─────────────────────────────────────────────────────────────
-- Picked at random by EconomyScript. Multipliers default to 1 when omitted.
GameConfig.MarketEvents = {
	{ id = "PoliceLockdown", name = "POLICE LOCKDOWN",     desc = "Patrols are everywhere — risk pays: sell prices +25%", sellMult = 1.25, detectionMult = 1.5 },
	{ id = "SupplyShortage", name = "SUPPLY SHORTAGE",     desc = "%s is scarce — its price spiked +60%", randomItem = true, itemSellMult = 1.6, itemBuyMult = 1.4 },
	{ id = "RichBuyers",     name = "RICH BUYERS IN TOWN", desc = "Luxury goods are selling way above market", sellMultItems = { LuxuryWatches = 1.6, StolenTech = 1.4 } },
	{ id = "WarehouseRaid",  name = "WAREHOUSE RAID",      desc = "Stock got seized — dealer buy prices +30%", buyMult = 1.3 },
	{ id = "MarketCrash",    name = "BLACK MARKET CRASH",  desc = "Buyers vanished — all sell prices -40%", sellMult = 0.6 },
}

GameConfig.EVENT_DURATION     = 90   -- seconds an event stays active
GameConfig.EVENT_MIN_INTERVAL = 150  -- seconds between events (min)
GameConfig.EVENT_MAX_INTERVAL = 240  -- seconds between events (max)

-- ── Missions ──────────────────────────────────────────────────────────────────
-- Completed in order from the mission board in the hideout.
-- goal types: sell (item?, district?, count), wantedEscape (reach level then hit 0),
--             steal (count), survive (raids survived)
GameConfig.Missions = {
	{ id = "FirstRun",     name = "First Run",      desc = "Sell 3 Fake IDs at the Docks fence.",                     goal = { type = "sell", item = "FakeID", district = "Docks", count = 3 },  rewardCash = 500,  rewardRep = 10 },
	{ id = "CleanGetaway", name = "Clean Getaway",  desc = "Reach wanted level 3, then lose the heat completely.",    goal = { type = "wantedEscape", level = 3 },                              rewardCash = 800,  rewardRep = 15 },
	{ id = "WarehouseJob", name = "The Warehouse Job", desc = "Crack 3 warehouse crates with lockpicks.",             goal = { type = "steal", count = 3 },                                     rewardCash = 1200, rewardRep = 20 },
	{ id = "HighSociety",  name = "High Society",   desc = "Sell 5 items of any kind in Gold Heights.",               goal = { type = "sell", district = "RichDistrict", count = 5 },          rewardCash = 2500, rewardRep = 40 },
	{ id = "BigShipment",  name = "The Big Shipment", desc = "Move 10 items through the Docks fence.",                goal = { type = "sell", district = "Docks", count = 10 },                 rewardCash = 3000, rewardRep = 50 },
	{ id = "Untouchable",  name = "Untouchable",    desc = "Survive a hideout raid (get raided with a Guard hired).", goal = { type = "survive", count = 1 },                                   rewardCash = 5000, rewardRep = 75 },
}

return GameConfig
