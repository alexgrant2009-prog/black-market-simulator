-- InventoryModule
-- Place as ModuleScript inside ReplicatedStorage/Modules
-- Manages per-player storage on the server. Two stores per player:
--   carried — what you're smuggling on you (police can confiscate it)
--   vault   — goods stashed at the hideout (safe from busts, lost partly in raids)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

local InventoryModule = {}

-- { [player] = { carried = { itemName = amount }, vault = { itemName = amount } } }
local inventories = {}

local function blankStore()
	local store = {}
	for _, item in ipairs(GameConfig.ItemOrder) do
		store[item] = 0
	end
	return store
end

local function ensurePlayer(player)
	if not inventories[player] then
		inventories[player] = { carried = blankStore(), vault = blankStore() }
	end
end

function InventoryModule.Init(player)
	ensurePlayer(player)
end

function InventoryModule.Remove(player)
	inventories[player] = nil
end

-- ── Carried items ─────────────────────────────────────────────────────────────
function InventoryModule.AddItem(player, itemName, amount)
	ensurePlayer(player)
	local store = inventories[player].carried
	store[itemName] = (store[itemName] or 0) + amount
end

function InventoryModule.RemoveItem(player, itemName, amount)
	ensurePlayer(player)
	local store = inventories[player].carried
	local current = store[itemName] or 0
	local removed = math.min(current, amount)
	store[itemName] = current - removed
	return removed
end

function InventoryModule.GetItemAmount(player, itemName)
	ensurePlayer(player)
	return inventories[player].carried[itemName] or 0
end

function InventoryModule.GetCarriedCount(player)
	ensurePlayer(player)
	local total = 0
	for _, amt in pairs(inventories[player].carried) do
		total = total + amt
	end
	return total
end

-- Returns true if the player carries at least one illegal item (all goods are).
function InventoryModule.HasIllegalItems(player)
	return InventoryModule.GetCarriedCount(player) > 0
end

-- Highest risk rating among carried items — riskier cargo draws more heat.
function InventoryModule.GetCarriedRisk(player)
	ensurePlayer(player)
	local risk = 0
	for item, amt in pairs(inventories[player].carried) do
		local cfg = GameConfig.Items[item]
		if cfg and amt > 0 and cfg.risk > risk then
			risk = cfg.risk
		end
	end
	return risk
end

-- Removes all carried items; returns { itemName = amount } that was confiscated.
function InventoryModule.ClearIllegalItems(player)
	ensurePlayer(player)
	local confiscated = {}
	local store = inventories[player].carried
	for item, amt in pairs(store) do
		if amt > 0 then
			confiscated[item] = amt
			store[item] = 0
		end
	end
	return confiscated
end

-- ── Vault items ───────────────────────────────────────────────────────────────
function InventoryModule.AddVaultItem(player, itemName, amount)
	ensurePlayer(player)
	local store = inventories[player].vault
	store[itemName] = (store[itemName] or 0) + amount
end

function InventoryModule.RemoveVaultItem(player, itemName, amount)
	ensurePlayer(player)
	local store = inventories[player].vault
	local current = store[itemName] or 0
	local removed = math.min(current, amount)
	store[itemName] = current - removed
	return removed
end

function InventoryModule.GetVaultCount(player)
	ensurePlayer(player)
	local total = 0
	for _, amt in pairs(inventories[player].vault) do
		total = total + amt
	end
	return total
end

-- Moves everything carried into the vault, up to vaultSpace slots.
-- Returns the number of items deposited.
function InventoryModule.DepositAll(player, vaultSpace)
	ensurePlayer(player)
	local inv = inventories[player]
	local deposited = 0
	for _, item in ipairs(GameConfig.ItemOrder) do
		local amt = inv.carried[item] or 0
		if amt > 0 and vaultSpace > 0 then
			local moved = math.min(amt, vaultSpace)
			inv.carried[item] = amt - moved
			inv.vault[item] = (inv.vault[item] or 0) + moved
			vaultSpace = vaultSpace - moved
			deposited = deposited + moved
		end
	end
	return deposited
end

-- Moves everything in the vault back into carried, up to carrySpace slots.
-- Returns the number of items withdrawn.
function InventoryModule.WithdrawAll(player, carrySpace)
	ensurePlayer(player)
	local inv = inventories[player]
	local withdrawn = 0
	for _, item in ipairs(GameConfig.ItemOrder) do
		local amt = inv.vault[item] or 0
		if amt > 0 and carrySpace > 0 then
			local moved = math.min(amt, carrySpace)
			inv.vault[item] = amt - moved
			inv.carried[item] = (inv.carried[item] or 0) + moved
			carrySpace = carrySpace - moved
			withdrawn = withdrawn + moved
		end
	end
	return withdrawn
end

-- Removes `fraction` (0–1) of every vault stack; returns total items lost.
-- Used by police raids.
function InventoryModule.RaidVault(player, fraction)
	ensurePlayer(player)
	local store = inventories[player].vault
	local lost = 0
	for item, amt in pairs(store) do
		local taken = math.floor(amt * fraction)
		store[item] = amt - taken
		lost = lost + taken
	end
	return lost
end

-- Picks the most valuable vault item (for the Courier worker). Returns name or nil.
function InventoryModule.GetBestVaultItem(player)
	ensurePlayer(player)
	local bestItem, bestValue = nil, 0
	for item, amt in pairs(inventories[player].vault) do
		local cfg = GameConfig.Items[item]
		if cfg and amt > 0 and cfg.sell > bestValue then
			bestItem, bestValue = item, cfg.sell
		end
	end
	return bestItem
end

-- ── Snapshots & persistence ───────────────────────────────────────────────────
function InventoryModule.GetAll(player)
	ensurePlayer(player)
	local inv = inventories[player]
	local copy = { carried = {}, vault = {} }
	for k, v in pairs(inv.carried) do copy.carried[k] = v end
	for k, v in pairs(inv.vault)   do copy.vault[k]   = v end
	return copy
end

function InventoryModule.Serialize(player)
	return InventoryModule.GetAll(player)
end

function InventoryModule.Load(player, data)
	ensurePlayer(player)
	if type(data) ~= "table" then return end
	local inv = inventories[player]
	for _, item in ipairs(GameConfig.ItemOrder) do
		inv.carried[item] = (data.carried and tonumber(data.carried[item])) or 0
		inv.vault[item]   = (data.vault   and tonumber(data.vault[item]))   or 0
	end
end

return InventoryModule
