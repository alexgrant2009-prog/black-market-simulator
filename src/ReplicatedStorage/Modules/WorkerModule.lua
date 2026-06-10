-- WorkerModule
-- Place as ModuleScript inside ReplicatedStorage/Modules
-- Tracks hired workers per player. Worker behaviour loops live in WorkerScript;
-- other systems just ask "does this player have a Hacker?" etc.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig    = require(Modules:WaitForChild("GameConfig"))
local UpgradeModule = require(Modules:WaitForChild("UpgradeModule"))

local WorkerModule = {}

-- { [player] = { workerType = true } }
local hired = {}

local function ensure(player)
	if not hired[player] then
		hired[player] = {}
	end
end

function WorkerModule.Init(player)
	ensure(player)
end

function WorkerModule.Remove(player)
	hired[player] = nil
end

function WorkerModule.Has(player, workerType)
	ensure(player)
	return hired[player][workerType] == true
end

function WorkerModule.GetHiredCount(player)
	ensure(player)
	local count = 0
	for _ in pairs(hired[player]) do
		count = count + 1
	end
	return count
end

-- Attempts to hire a worker. Returns true, or false + reason.
function WorkerModule.Hire(player, workerType, cashStat, repStat)
	ensure(player)
	local def = GameConfig.Workers[workerType]
	if not def then
		return false, "Unknown worker"
	end
	if hired[player][workerType] then
		return false, "Already hired"
	end
	if WorkerModule.GetHiredCount(player) >= UpgradeModule.GetWorkerSlots(player) then
		return false, "No free worker slots (upgrade Worker Room)"
	end
	if repStat.Value < def.repRequired then
		return false, "Need " .. def.repRequired .. " reputation"
	end
	if workerType == "Producer" and not UpgradeModule.HasCraftingTable(player) then
		return false, "Producer needs the Crafting Table upgrade"
	end
	if cashStat.Value < def.cost then
		return false, "Not enough cash ($" .. def.cost .. ")"
	end
	cashStat.Value = cashStat.Value - def.cost
	hired[player][workerType] = true
	return true
end

-- Sell-price bonus from the Negotiator.
function WorkerModule.GetSellMultiplier(player)
	return WorkerModule.Has(player, "Negotiator") and 1.1 or 1.0
end

-- Wanted decay speed multiplier from the Hacker (2 = decays twice as fast).
function WorkerModule.GetWantedDecayMultiplier(player)
	return WorkerModule.Has(player, "Hacker") and 2 or 1
end

-- ── Snapshots & persistence ───────────────────────────────────────────────────
function WorkerModule.GetAll(player)
	ensure(player)
	local list = {}
	for workerType in pairs(hired[player]) do
		table.insert(list, workerType)
	end
	table.sort(list)
	return list
end

function WorkerModule.Serialize(player)
	return WorkerModule.GetAll(player)
end

function WorkerModule.Load(player, data)
	ensure(player)
	if type(data) ~= "table" then return end
	for _, workerType in ipairs(data) do
		if GameConfig.Workers[workerType] then
			hired[player][workerType] = true
		end
	end
end

return WorkerModule
