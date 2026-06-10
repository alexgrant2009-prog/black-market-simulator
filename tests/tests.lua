-- ── Tests ─────────────────────────────────────────────────────────────────────
local failures = 0
local function check(cond, label)
	if cond then
		print("PASS  " .. label)
	else
		failures = failures + 1
		print("FAIL  " .. label)
	end
end

local GameConfig = require({ __module = "GameConfig" })
local Inventory  = require({ __module = "InventoryModule" })
local Price      = require({ __module = "PriceModule" })
local Upgrade    = require({ __module = "UpgradeModule" })
local Worker     = require({ __module = "WorkerModule" })
local Vehicle    = require({ __module = "VehicleModule" })
local Gear       = require({ __module = "GearModule" })
local Mission    = require({ __module = "MissionModule" })

local cashStat = { Value = 100000 }
local repStat  = { Value = 1000 }
local player = {
	Name = "Tester", UserId = 1,
	FindFirstChild = function(_, name)
		if name == "leaderstats" then
			return {
				FindFirstChild = function(_, statName)
					if statName == "Cash" then return cashStat end
					if statName == "Reputation" then return repStat end
					return nil
				end,
			}
		end
		return nil
	end,
}

-- Inventory
Inventory.Init(player)
Inventory.AddItem(player, "FakeID", 3)
check(Inventory.GetItemAmount(player, "FakeID") == 3, "inventory add/get")
check(Inventory.GetCarriedCount(player) == 3, "carried count")
check(Inventory.HasIllegalItems(player) == true, "has illegal items")
check(Inventory.GetCarriedRisk(player) == 1, "carried risk")
Inventory.AddItem(player, "LuxuryWatches", 1)
check(Inventory.GetCarriedRisk(player) == 4, "carried risk takes max")

-- Vault
local deposited = Inventory.DepositAll(player, 2)
check(deposited == 2, "deposit respects vault space")
check(Inventory.GetVaultCount(player) == 2, "vault count")
local confiscated = Inventory.ClearIllegalItems(player)
local total = 0
for _, n in pairs(confiscated) do total = total + n end
check(total == 2 and Inventory.GetCarriedCount(player) == 0, "bust confiscates carried only")
check(Inventory.GetVaultCount(player) == 2, "vault safe from bust")
local lost = Inventory.RaidVault(player, 0.5)
check(lost == 1 and Inventory.GetVaultCount(player) == 1, "raid takes fraction of vault")

-- Prices
local base = Price.GetSellPrice("FakeID")
Price.RecordSale("FakeID", 10)
local depressed = Price.GetSellPrice("FakeID")
check(depressed < base, "supply depresses sell price")
Price.SetEvent({ id = "MarketCrash", sellMult = 0.6, endsAt = os.clock() + 60 })
check(Price.GetSellPrice("FakeID") < depressed, "crash event lowers prices")
Price.SetEvent({ id = "WarehouseRaid", buyMult = 1.3, endsAt = os.clock() + 60 })
check(Price.GetBuyPrice("FakeID") == math.floor(150 * 1.3), "event raises buy price")
Price.SetEvent(nil)
check(Price.GetSellPrice("StolenTech", 1.35) > Price.GetSellPrice("StolenTech", 0.9),
	"district multiplier raises payout")

-- Upgrades
Upgrade.Init(player)
check(Upgrade.GetMaxStorage(player) == 20, "base carry slots")
local ok = Upgrade.Purchase(player, "Storage", cashStat)
check(ok and Upgrade.GetMaxStorage(player) == 30, "storage upgrade adds slots")
check(Upgrade.GetUpgradeCost(player, "Storage") == math.floor(500 * 1.8), "cost scales per level")
check(Upgrade.GetVaultCapacity(player) == 0, "no vault by default")
Upgrade.Purchase(player, "Vault", cashStat)
check(Upgrade.GetVaultCapacity(player) == 10, "vault upgrade adds capacity")
check(Upgrade.GetDetectionMultiplier(player) == 1.0, "no disguise station yet")
Upgrade.Purchase(player, "DisguiseStation", cashStat)
check(Upgrade.GetDetectionMultiplier(player) == 0.7, "disguise station reduces detection")

-- Workers
Worker.Init(player)
local hireOk, reason = Worker.Hire(player, "Scout", cashStat, repStat)
check(not hireOk and tostring(reason):find("slots") ~= nil, "hire blocked without worker room")
Upgrade.Purchase(player, "WorkerRoom", cashStat)
hireOk = Worker.Hire(player, "Scout", cashStat, repStat)
check(hireOk and Worker.Has(player, "Scout"), "hire works with a slot")
hireOk, reason = Worker.Hire(player, "Producer", cashStat, repStat)
check(not hireOk, "second hire blocked (1 slot)")
check(Worker.GetSellMultiplier(player) == 1.0, "no negotiator bonus")
check(Worker.GetWantedDecayMultiplier(player) == 1, "no hacker bonus")

-- Vehicles
Vehicle.Init(player)
local buyOk, buyReason = Vehicle.Buy(player, "Bicycle", cashStat, repStat)
check(not buyOk and tostring(buyReason):find("Garage") ~= nil, "vehicle gated by garage")
Upgrade.Purchase(player, "Garage", cashStat)
buyOk = Vehicle.Buy(player, "Bicycle", cashStat, repStat)
check(buyOk, "vehicle purchase works")
check(Vehicle.GetSpeed(player) == 16, "on foot speed before deploy")
Vehicle.SetActive(player, "Bicycle")
check(Vehicle.GetSpeed(player) == 24 and Vehicle.GetCarryBonus(player) == 5, "deployed vehicle stats")
check(Vehicle.GetSuspicion(player) == 0.9, "vehicle suspicion")

-- Gear
Gear.Init(player)
local _, gearReason = Gear.Buy(player, "Bogus", cashStat, repStat)
check(gearReason == "Unknown gear", "unknown gear rejected")
Gear.Buy(player, "SmokeBomb", cashStat, repStat)
Gear.Buy(player, "SmokeBomb", cashStat, repStat)
check(Gear.GetCount(player, "SmokeBomb") == 2, "consumables stack")
check(Gear.ConsumeOne(player, "SmokeBomb") and Gear.GetCount(player, "SmokeBomb") == 1, "consume one")
Gear.Buy(player, "Disguise", cashStat, repStat)
local dup = Gear.Buy(player, "Disguise", cashStat, repStat)
check(dup == false, "passive gear can't be bought twice")
check(math.abs(Gear.GetDetectionMultiplier(player) - 0.75) < 1e-9, "disguise detection multiplier")

-- Missions
Mission.Init(player)
local mission = Mission.Accept(player)
check(mission ~= nil and mission.id == "FirstRun", "first mission accepted")
local cashBefore = cashStat.Value
Mission.RecordProgress(player, "sell", { item = "FakeID", district = "Docks", amount = 3 })
check(cashStat.Value == cashBefore + 500, "mission completion pays reward")
check(Mission.GetNextAvailable(player).id == "CleanGetaway", "chain advances")
mission = Mission.Accept(player)
Mission.RecordProgress(player, "wantedChanged", { level = 3 })
Mission.RecordProgress(player, "wantedChanged", { level = 0 })
check(Mission.GetNextAvailable(player).id == "WarehouseJob", "wanted escape mission completes")

-- Persistence round-trip
local snapshot = {
	inventory = Inventory.Serialize(player),
	upgrades  = Upgrade.Serialize(player),
	workers   = Worker.Serialize(player),
	vehicles  = Vehicle.Serialize(player),
	gear      = Gear.Serialize(player),
	missions  = Mission.Serialize(player),
}
local player2 = { Name = "Loader", UserId = 2, FindFirstChild = player.FindFirstChild }
Inventory.Init(player2); Inventory.Load(player2, snapshot.inventory)
Upgrade.Init(player2);   Upgrade.Load(player2, snapshot.upgrades)
Worker.Init(player2);    Worker.Load(player2, snapshot.workers)
Vehicle.Init(player2);   Vehicle.Load(player2, snapshot.vehicles)
Gear.Init(player2);      Gear.Load(player2, snapshot.gear)
Mission.Init(player2);   Mission.Load(player2, snapshot.missions)
check(Inventory.GetVaultCount(player2) == Inventory.GetVaultCount(player), "inventory round-trip")
check(Upgrade.GetMaxStorage(player2) == Upgrade.GetMaxStorage(player), "upgrades round-trip")
check(Worker.Has(player2, "Scout"), "workers round-trip")
check(Vehicle.GetActive(player2) == "Bicycle", "vehicles round-trip")
check(Gear.GetCount(player2, "SmokeBomb") == 1, "gear round-trip")
check(Mission.GetNextAvailable(player2).id == "WarehouseJob", "missions round-trip")

if failures == 0 then
	print("\nALL TESTS PASSED")
else
	print("\n" .. failures .. " FAILURES")
	error("test failures")
end
