-- InventoryModule
-- Place as ModuleScript inside ReplicatedStorage/Modules
-- Manages per-player inventory on the server.

local InventoryModule = {}

-- { [player] = { itemName = amount, ... } }
local inventories = {}

local LEGAL_ITEMS = {} -- empty: all tracked items are illegal for v1

local ITEMS = {
	"FakeID",
	"StolenTech",
	"RareMedicine",
}

local function ensurePlayer(player)
	if not inventories[player] then
		inventories[player] = {}
		for _, item in ipairs(ITEMS) do
			inventories[player][item] = 0
		end
	end
end

function InventoryModule.Init(player)
	ensurePlayer(player)
end

function InventoryModule.Remove(player)
	inventories[player] = nil
end

function InventoryModule.AddItem(player, itemName, amount)
	ensurePlayer(player)
	if inventories[player][itemName] == nil then
		inventories[player][itemName] = 0
	end
	inventories[player][itemName] = inventories[player][itemName] + amount
end

function InventoryModule.RemoveItem(player, itemName, amount)
	ensurePlayer(player)
	local current = inventories[player][itemName] or 0
	local removed = math.min(current, amount)
	inventories[player][itemName] = current - removed
	return removed
end

function InventoryModule.GetItemAmount(player, itemName)
	ensurePlayer(player)
	return inventories[player][itemName] or 0
end

-- Returns true if the player carries at least one illegal item.
function InventoryModule.HasIllegalItems(player)
	ensurePlayer(player)
	for _, item in ipairs(ITEMS) do
		if LEGAL_ITEMS[item] == nil and (inventories[player][item] or 0) > 0 then
			return true
		end
	end
	return false
end

-- Removes all illegal items and returns a table of { itemName = amount } that was confiscated.
function InventoryModule.ClearIllegalItems(player)
	ensurePlayer(player)
	local confiscated = {}
	for _, item in ipairs(ITEMS) do
		if LEGAL_ITEMS[item] == nil then
			local amt = inventories[player][item] or 0
			if amt > 0 then
				confiscated[item] = amt
				inventories[player][item] = 0
			end
		end
	end
	return confiscated
end

function InventoryModule.GetAll(player)
	ensurePlayer(player)
	local copy = {}
	for k, v in pairs(inventories[player]) do
		copy[k] = v
	end
	return copy
end

return InventoryModule
