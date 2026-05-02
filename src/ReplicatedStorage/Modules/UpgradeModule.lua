-- UpgradeModule
-- Place as ModuleScript inside ReplicatedStorage/Modules
-- Tracks hideout upgrade levels per player and applies their effects.

local UpgradeModule = {}

-- Upgrade definitions: each entry has a cost per level and a max level.
local UPGRADES = {
	Storage     = { baseCost = 500,  costMultiplier = 1.8, maxLevel = 5 },
	Security    = { baseCost = 750,  costMultiplier = 2.0, maxLevel = 5 },
	WorkerSpeed = { baseCost = 600,  costMultiplier = 1.6, maxLevel = 5 },
}

-- { [player] = { upgradeName = level } }
local playerLevels = {}

local function ensure(player)
	if not playerLevels[player] then
		playerLevels[player] = {
			Storage     = 0,
			Security    = 0,
			WorkerSpeed = 0,
		}
	end
end

function UpgradeModule.Init(player)
	ensure(player)
end

function UpgradeModule.Remove(player)
	playerLevels[player] = nil
end

function UpgradeModule.GetLevel(player, upgradeName)
	ensure(player)
	return playerLevels[player][upgradeName] or 0
end

-- Returns the cash cost to buy the next level, or nil if maxed.
function UpgradeModule.GetUpgradeCost(player, upgradeName)
	ensure(player)
	local def = UPGRADES[upgradeName]
	if not def then return nil end
	local level = playerLevels[player][upgradeName] or 0
	if level >= def.maxLevel then return nil end
	return math.floor(def.baseCost * (def.costMultiplier ^ level))
end

-- Attempts to purchase the next level. Returns true + new level, or false + reason.
function UpgradeModule.Purchase(player, upgradeName, cashStat)
	ensure(player)
	local def = UPGRADES[upgradeName]
	if not def then
		return false, "Unknown upgrade"
	end
	local level = playerLevels[player][upgradeName] or 0
	if level >= def.maxLevel then
		return false, "Already maxed"
	end
	local cost = UpgradeModule.GetUpgradeCost(player, upgradeName)
	if cashStat.Value < cost then
		return false, "Not enough cash"
	end
	cashStat.Value = cashStat.Value - cost
	playerLevels[player][upgradeName] = level + 1
	return true, level + 1
end

-- Returns max item slots based on Storage upgrade.
-- Base = 20 slots; each Storage level adds 10.
function UpgradeModule.GetMaxStorage(player)
	ensure(player)
	return 20 + (playerLevels[player].Storage or 0) * 10
end

-- Returns the wanted-level detection multiplier from Security upgrade.
-- Security 0 = 1.0 (full detection), Security 5 = 0.5 (half detection rate).
function UpgradeModule.GetSecurityMultiplier(player)
	ensure(player)
	local lvl = playerLevels[player].Security or 0
	return 1.0 - (lvl * 0.1)
end

-- Returns worker task interval in seconds; WorkerSpeed reduces it.
-- Base = 60 s; each level cuts it by 8 s.
function UpgradeModule.GetWorkerInterval(player)
	ensure(player)
	local lvl = playerLevels[player].WorkerSpeed or 0
	return math.max(20, 60 - lvl * 8)
end

function UpgradeModule.GetAllLevels(player)
	ensure(player)
	local copy = {}
	for k, v in pairs(playerLevels[player]) do
		copy[k] = v
	end
	return copy
end

return UpgradeModule
