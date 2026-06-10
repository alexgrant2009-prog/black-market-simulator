-- VehicleModule
-- Place as ModuleScript inside ReplicatedStorage/Modules
-- Tracks vehicle ownership and which vehicle is deployed. A deployed vehicle
-- changes the player's speed, carry capacity, and police suspicion; the
-- physical deploy (speed + visual) is applied by VehicleScript.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig    = require(Modules:WaitForChild("GameConfig"))
local UpgradeModule = require(Modules:WaitForChild("UpgradeModule"))

local VehicleModule = {}

-- { [player] = { owned = { vehicleName = true }, active = vehicleName or nil } }
local garages = {}

local function ensure(player)
	if not garages[player] then
		garages[player] = { owned = {}, active = nil }
	end
end

function VehicleModule.Init(player)
	ensure(player)
end

function VehicleModule.Remove(player)
	garages[player] = nil
end

function VehicleModule.Owns(player, vehicleName)
	ensure(player)
	return garages[player].owned[vehicleName] == true
end

-- Attempts to buy a vehicle. Returns true, or false + reason.
function VehicleModule.Buy(player, vehicleName, cashStat, repStat)
	ensure(player)
	local def = GameConfig.Vehicles[vehicleName]
	if not def then
		return false, "Unknown vehicle"
	end
	if garages[player].owned[vehicleName] then
		return false, "Already owned"
	end
	if UpgradeModule.GetGarageLevel(player) < def.garageLevel then
		return false, "Needs Garage level " .. def.garageLevel
	end
	if repStat.Value < def.repRequired then
		return false, "Need " .. def.repRequired .. " reputation"
	end
	if cashStat.Value < def.cost then
		return false, "Not enough cash ($" .. def.cost .. ")"
	end
	cashStat.Value = cashStat.Value - def.cost
	garages[player].owned[vehicleName] = true
	return true
end

-- Sets the deployed vehicle (nil to go on foot). Returns true, or false + reason.
function VehicleModule.SetActive(player, vehicleName)
	ensure(player)
	if vehicleName == nil then
		garages[player].active = nil
		return true
	end
	if not garages[player].owned[vehicleName] then
		return false, "Not owned"
	end
	garages[player].active = vehicleName
	return true
end

function VehicleModule.GetActive(player)
	ensure(player)
	return garages[player].active
end

local function activeDef(player)
	local name = VehicleModule.GetActive(player)
	return name and GameConfig.Vehicles[name] or nil
end

-- WalkSpeed while deployed (16 = Roblox default on foot).
function VehicleModule.GetSpeed(player)
	local def = activeDef(player)
	return def and def.speed or 16
end

function VehicleModule.GetCarryBonus(player)
	local def = activeDef(player)
	return def and def.carryBonus or 0
end

-- Police detection multiplier from the deployed vehicle.
function VehicleModule.GetSuspicion(player)
	local def = activeDef(player)
	return def and def.suspicion or 1.0
end

-- ── Snapshots & persistence ───────────────────────────────────────────────────
function VehicleModule.GetAll(player)
	ensure(player)
	local owned = {}
	for name in pairs(garages[player].owned) do
		table.insert(owned, name)
	end
	table.sort(owned)
	return { owned = owned, active = garages[player].active }
end

function VehicleModule.Serialize(player)
	return VehicleModule.GetAll(player)
end

function VehicleModule.Load(player, data)
	ensure(player)
	if type(data) ~= "table" then return end
	for _, name in ipairs(data.owned or {}) do
		if GameConfig.Vehicles[name] then
			garages[player].owned[name] = true
		end
	end
	if data.active and garages[player].owned[data.active] then
		garages[player].active = data.active
	end
end

return VehicleModule
