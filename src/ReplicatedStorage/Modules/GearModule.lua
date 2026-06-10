-- GearModule
-- Place as ModuleScript inside ReplicatedStorage/Modules
-- Tracks gear per player. Passive gear (Disguise, GPS Jammer…) is owned once;
-- consumable gear (Smoke Bomb, Lockpick) stacks and is used up.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))

local GearModule = {}

-- { [player] = { gearName = count } }  (passive gear: count is 1)
local gear = {}

local function ensure(player)
	if not gear[player] then
		gear[player] = {}
	end
end

function GearModule.Init(player)
	ensure(player)
end

function GearModule.Remove(player)
	gear[player] = nil
end

function GearModule.GetCount(player, gearName)
	ensure(player)
	return gear[player][gearName] or 0
end

function GearModule.Has(player, gearName)
	return GearModule.GetCount(player, gearName) > 0
end

-- Attempts to buy one unit of gear. Returns true, or false + reason.
function GearModule.Buy(player, gearName, cashStat, repStat)
	ensure(player)
	local def = GameConfig.Gear[gearName]
	if not def then
		return false, "Unknown gear"
	end
	if not def.consumable and GearModule.Has(player, gearName) then
		return false, "Already owned"
	end
	if repStat.Value < def.repRequired then
		return false, "Need " .. def.repRequired .. " reputation"
	end
	if cashStat.Value < def.cost then
		return false, "Not enough cash ($" .. def.cost .. ")"
	end
	cashStat.Value = cashStat.Value - def.cost
	gear[player][gearName] = (gear[player][gearName] or 0) + 1
	return true
end

-- Uses up one unit of a consumable. Returns true if one was consumed.
function GearModule.ConsumeOne(player, gearName)
	ensure(player)
	local def = GameConfig.Gear[gearName]
	if not def or not def.consumable then return false end
	local count = gear[player][gearName] or 0
	if count <= 0 then return false end
	gear[player][gearName] = count - 1
	return true
end

-- ── Effect getters ────────────────────────────────────────────────────────────

-- Combined police detection multiplier from passive gear.
function GearModule.GetDetectionMultiplier(player)
	local mult = 1.0
	if GearModule.Has(player, "Disguise") then
		mult = mult * 0.75
	end
	if GearModule.Has(player, "HiddenBackpack") then
		mult = mult * 0.8
	end
	return mult
end

function GearModule.GetCarryBonus(player)
	return GearModule.Has(player, "HiddenBackpack") and 10 or 0
end

-- Police chase speed multiplier (GPS Jammer slows pursuers).
function GearModule.GetChaseSpeedMultiplier(player)
	return GearModule.Has(player, "GPSJammer") and 0.8 or 1.0
end

-- True if the player slips through a checkpoint thanks to a Fake License.
function GearModule.RollCheckpointPass(player)
	return GearModule.Has(player, "FakeLicense") and math.random() < 0.5
end

-- ── Snapshots & persistence ───────────────────────────────────────────────────
function GearModule.GetAll(player)
	ensure(player)
	local copy = {}
	for name, count in pairs(gear[player]) do
		copy[name] = count
	end
	return copy
end

function GearModule.Serialize(player)
	return GearModule.GetAll(player)
end

function GearModule.Load(player, data)
	ensure(player)
	if type(data) ~= "table" then return end
	for name, count in pairs(data) do
		if GameConfig.Gear[name] then
			gear[player][name] = math.max(0, math.floor(tonumber(count) or 0))
		end
	end
end

return GearModule
