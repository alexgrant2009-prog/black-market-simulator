-- BuySellScript
-- Place as Script inside ServerScriptService
-- Wires up ProximityPrompts on BuyNPC and SellNPC and handles transactions.
-- Also starts the PriceModule decay loop.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace         = game:GetService("Workspace")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local InventoryModule = require(Modules:WaitForChild("InventoryModule"))
local PriceModule     = require(Modules:WaitForChild("PriceModule"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

PriceModule.StartDecay()

-- ── Helpers ───────────────────────────────────────────────────────────────────
local function getStats(player)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then return nil end
	return ls:FindFirstChild("Cash"), ls:FindFirstChild("Reputation")
end

local function notify(player, message)
	-- Simple: push a hint via a ScreenGui created on the client via a remote.
	-- For v1 we use the Hint (deprecated but functional for testing).
	-- Replace with a proper GUI remote in v2.
	local hint = Instance.new("Hint")
	hint.Text = message
	hint.Parent = player
	task.delay(3, function()
		if hint and hint.Parent then hint:Destroy() end
	end)
end

-- ── Buy NPC ───────────────────────────────────────────────────────────────────
-- Expects: Workspace.NPCs.BuyNPC  (a Model or Part)
--          with a ProximityPrompt named "BuyPrompt_<ItemName>"  (one per item)
--   OR a single ProximityPrompt that opens a menu handled via RemoteEvent.
--
-- v1 approach: one ProximityPrompt per item, named BuyPrompt_FakeID, etc.

local BUY_ITEMS = { "FakeID", "StolenTech", "RareMedicine" }

local function setupBuyNPC(npc)
	for _, itemName in ipairs(BUY_ITEMS) do
		local prompt = npc:FindFirstChild("BuyPrompt_" .. itemName, true)
		if not prompt then
			-- Auto-create a ProximityPrompt on the NPC's PrimaryPart or first BasePart.
			local part = npc:IsA("Model") and (npc.PrimaryPart or npc:FindFirstChildWhichIsA("BasePart")) or npc
			if part then
				prompt = Instance.new("ProximityPrompt")
				prompt.Name = "BuyPrompt_" .. itemName
				prompt.ActionText = "Buy " .. itemName
				prompt.ObjectText = "Black Market"
				prompt.HoldDuration = 0.5
				prompt.MaxActivationDistance = 8
				prompt.Parent = part
			end
		end

		if prompt then
			prompt.Triggered:Connect(function(player)
				local cash, _ = getStats(player)
				if not cash then return end

				local price = PriceModule.GetBuyPrice(itemName)
				if cash.Value < price then
					notify(player, "Not enough cash! Need $" .. price)
					return
				end

				cash.Value = cash.Value - price
				InventoryModule.AddItem(player, itemName, 1)
				notify(player, "Bought 1x " .. itemName .. " for $" .. price)
			end)
		end
	end
end

-- ── Sell NPC ──────────────────────────────────────────────────────────────────
-- Expects: Workspace.NPCs.SellNPC
-- One ProximityPrompt per item, named SellPrompt_<ItemName>.

local function setupSellNPC(npc)
	for _, itemName in ipairs(BUY_ITEMS) do
		local prompt = npc:FindFirstChild("SellPrompt_" .. itemName, true)
		if not prompt then
			local part = npc:IsA("Model") and (npc.PrimaryPart or npc:FindFirstChildWhichIsA("BasePart")) or npc
			if part then
				prompt = Instance.new("ProximityPrompt")
				prompt.Name = "SellPrompt_" .. itemName
				prompt.ActionText = "Sell " .. itemName
				prompt.ObjectText = "Fence"
				prompt.HoldDuration = 0.5
				prompt.MaxActivationDistance = 8
				prompt.Parent = part
			end
		end

		if prompt then
			prompt.Triggered:Connect(function(player)
				local cash, reputation = getStats(player)
				if not cash or not reputation then return end

				local amount = InventoryModule.GetItemAmount(player, itemName)
				if amount <= 0 then
					notify(player, "You have no " .. itemName .. " to sell.")
					return
				end

				local price = PriceModule.GetSellPrice(itemName)
				InventoryModule.RemoveItem(player, itemName, amount)
				PriceModule.RecordSale(itemName, amount)

				local earnings = price * amount
				cash.Value       = cash.Value + earnings
				reputation.Value = reputation.Value + amount  -- +1 rep per item sold

				notify(player, "Sold " .. amount .. "x " .. itemName .. " for $" .. earnings)
			end)
		end
	end
end

-- ── Wire up NPCs ──────────────────────────────────────────────────────────────
local NPCsFolder = Workspace:WaitForChild("NPCs", 10)

if NPCsFolder then
	local buyNPC = NPCsFolder:WaitForChild("BuyNPC",  10)
	local sellNPC = NPCsFolder:WaitForChild("SellNPC", 10)

	if buyNPC  then setupBuyNPC(buyNPC)   end
	if sellNPC then setupSellNPC(sellNPC) end
else
	warn("BuySellScript: Workspace.NPCs folder not found. Create it in the Workspace.")
end

-- ── RemoteEvent fallback (called from client UI in v2) ────────────────────────
Remotes.BuyItem.OnServerEvent:Connect(function(player, itemName, quantity)
	quantity = math.clamp(math.floor(quantity or 1), 1, 99)
	local cash, _ = getStats(player)
	if not cash then return end

	local price = PriceModule.GetBuyPrice(itemName)
	local total = price * quantity
	if cash.Value < total then return end

	cash.Value = cash.Value - total
	InventoryModule.AddItem(player, itemName, quantity)
end)

Remotes.SellItem.OnServerEvent:Connect(function(player, itemName, quantity)
	quantity = math.clamp(math.floor(quantity or 1), 1, 99)
	local cash, reputation = getStats(player)
	if not cash then return end

	local owned = InventoryModule.GetItemAmount(player, itemName)
	quantity = math.min(quantity, owned)
	if quantity <= 0 then return end

	local price = PriceModule.GetSellPrice(itemName)
	InventoryModule.RemoveItem(player, itemName, quantity)
	PriceModule.RecordSale(itemName, quantity)

	cash.Value       = cash.Value + price * quantity
	reputation.Value = reputation.Value + quantity
end)

-- GetPrices remote function
Remotes.GetPrices.OnServerInvoke = function(_player)
	return PriceModule.GetAllPrices()
end
