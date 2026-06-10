-- BuySellScript
-- Place as Script inside ServerScriptService
-- Wires up dealer/fence/gear-shop ProximityPrompts and warehouse crate theft.
-- Dealers are any Model/Part under Workspace.Dealers with attributes:
--   DealerType : "Buy" | "Sell" | "Gear"
--   District   : district key, e.g. "Docks" (used by Sell fences)
--   Items      : comma-separated item names (used by Buy dealers)
-- Also starts the PriceModule supply-decay loop.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace         = game:GetService("Workspace")

local Remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
	or error("BuySellScript: Remotes folder not found in ReplicatedStorage.")

local Modules = ReplicatedStorage:WaitForChild("Modules", 30)
	or error("BuySellScript: Modules folder not found in ReplicatedStorage.")
local GameConfig      = require(Modules:WaitForChild("GameConfig"))
local InventoryModule = require(Modules:WaitForChild("InventoryModule"))
local PriceModule     = require(Modules:WaitForChild("PriceModule"))
local UpgradeModule   = require(Modules:WaitForChild("UpgradeModule"))
local WorkerModule    = require(Modules:WaitForChild("WorkerModule"))
local VehicleModule   = require(Modules:WaitForChild("VehicleModule"))
local GearModule      = require(Modules:WaitForChild("GearModule"))
local MissionModule   = require(Modules:WaitForChild("MissionModule"))

PriceModule.StartDecay()

-- ── Helpers ───────────────────────────────────────────────────────────────────
local function getStats(player)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then return nil end
	return ls:FindFirstChild("Cash"), ls:FindFirstChild("Reputation"), ls:FindFirstChild("WantedLevel")
end

local function notify(player, message)
	Remotes.Notify:FireClient(player, message)
end

local function getCarryCapacity(player)
	return UpgradeModule.GetMaxStorage(player)
		+ VehicleModule.GetCarryBonus(player)
		+ GearModule.GetCarryBonus(player)
end

local function addWanted(player, amount)
	local _, _, wl = getStats(player)
	if not wl then return end
	wl.Value = math.clamp(wl.Value + amount, 0, GameConfig.Police.LOCKDOWN_WANTED_LEVEL)
	MissionModule.RecordProgress(player, "wantedChanged", { level = wl.Value })
end

local function promptOn(target, name, actionText, objectText, holdDuration)
	local existing = target:FindFirstChild(name, true)
	if existing then return existing end
	local part = target:IsA("Model")
		and (target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart"))
		or target
	if not part then return nil end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = holdDuration or 0.5
	prompt.MaxActivationDistance = 8
	prompt.Parent = part
	return prompt
end

-- ── Buy dealers ───────────────────────────────────────────────────────────────
local function setupBuyDealer(dealer)
	local itemList = dealer:GetAttribute("Items") or "FakeID"
	for itemName in string.gmatch(itemList, "[^,%s]+") do
		local cfg = GameConfig.Items[itemName]
		if cfg then
			local prompt = promptOn(dealer, "BuyPrompt_" .. itemName,
				"Buy " .. cfg.displayName, "Shady Dealer")
			if prompt then
				prompt.Triggered:Connect(function(player)
					local cash, rep = getStats(player)
					if not cash or not rep then return end

					if rep.Value < cfg.repRequired then
						notify(player, "Dealer doesn't trust you yet. Need " .. cfg.repRequired .. " rep.")
						return
					end
					if InventoryModule.GetCarriedCount(player) >= getCarryCapacity(player) then
						notify(player, "You can't carry any more! Stash goods in your vault.")
						return
					end
					local price = PriceModule.GetBuyPrice(itemName)
					if cash.Value < price then
						notify(player, "Not enough cash! Need $" .. price)
						return
					end

					cash.Value = cash.Value - price
					InventoryModule.AddItem(player, itemName, 1)
					notify(player, "Bought 1x " .. cfg.displayName .. " for $" .. price)

					-- Risky buys sometimes get noticed by a snitch.
					if math.random() < cfg.risk * 0.04 then
						addWanted(player, 1)
						notify(player, "A snitch saw the deal go down... (+1 wanted)")
					end
				end)
			end
		end
	end
end

-- ── Sell fences ───────────────────────────────────────────────────────────────
local function setupSellDealer(dealer)
	local district = dealer:GetAttribute("District") or "Slums"
	local districtCfg = GameConfig.Districts[district] or GameConfig.Districts.Slums

	for _, itemName in ipairs(GameConfig.ItemOrder) do
		local cfg = GameConfig.Items[itemName]
		local prompt = promptOn(dealer, "SellPrompt_" .. itemName,
			"Sell " .. cfg.displayName, "Fence — " .. districtCfg.displayName)

		if prompt then
			prompt.Triggered:Connect(function(player)
				local cash, rep = getStats(player)
				if not cash or not rep then return end

				if rep.Value < districtCfg.repRequired then
					notify(player, districtCfg.displayName .. " buyers need " .. districtCfg.repRequired .. " rep to deal with you.")
					return
				end
				local amount = InventoryModule.GetItemAmount(player, itemName)
				if amount <= 0 then
					notify(player, "You have no " .. cfg.displayName .. " to sell.")
					return
				end

				local price = PriceModule.GetSellPrice(itemName, districtCfg.sellMultiplier)
				price = math.floor(price * WorkerModule.GetSellMultiplier(player))

				InventoryModule.RemoveItem(player, itemName, amount)
				PriceModule.RecordSale(itemName, amount)

				local earnings = price * amount
				cash.Value = cash.Value + earnings
				rep.Value  = rep.Value + amount * cfg.risk -- riskier goods build rep faster

				notify(player, ("Sold %dx %s for $%d (%s rate)")
					:format(amount, cfg.displayName, earnings, districtCfg.displayName))
				MissionModule.RecordProgress(player, "sell",
					{ item = itemName, district = district, amount = amount })
			end)
		end
	end
end

-- ── Gear shop ─────────────────────────────────────────────────────────────────
local function setupGearDealer(dealer)
	for _, gearName in ipairs(GameConfig.GearOrder) do
		local cfg = GameConfig.Gear[gearName]
		local prompt = promptOn(dealer, "GearPrompt_" .. gearName,
			"Buy " .. cfg.displayName .. " ($" .. cfg.cost .. ")", "Gear Shop")

		if prompt then
			prompt.Triggered:Connect(function(player)
				local cash, rep = getStats(player)
				if not cash or not rep then return end
				local ok, reason = GearModule.Buy(player, gearName, cash, rep)
				if ok then
					notify(player, "Bought " .. cfg.displayName .. ". " .. cfg.desc)
				else
					notify(player, "Can't buy " .. cfg.displayName .. ": " .. reason)
				end
			end)
		end
	end
end

-- ── Warehouse crates (Lockpick theft) ─────────────────────────────────────────
local CRATE_COOLDOWN = 60
local CRATE_LOOT = { "CounterfeitGoods", "CounterfeitGoods", "StolenTech", "StolenTech", "EncryptedDrives" }

local function setupCrate(crate)
	local prompt = promptOn(crate, "CratePrompt", "Crack Crate (Lockpick)", "Warehouse Crate", 1.5)
	if not prompt then return end

	prompt.Triggered:Connect(function(player)
		local cash, rep = getStats(player)
		if not cash then return end

		if InventoryModule.GetCarriedCount(player) >= getCarryCapacity(player) then
			notify(player, "You can't carry any more!")
			return
		end
		if not GearModule.ConsumeOne(player, "Lockpick") then
			notify(player, "You need a Lockpick to crack this crate.")
			return
		end

		local loot = CRATE_LOOT[math.random(#CRATE_LOOT)]
		InventoryModule.AddItem(player, loot, 1)
		addWanted(player, 2)
		notify(player, "Cracked the crate: 1x " .. GameConfig.Items[loot].displayName .. " (+2 wanted)")
		MissionModule.RecordProgress(player, "steal", { amount = 1 })

		-- Crate needs time to be restocked.
		prompt.Enabled = false
		task.delay(CRATE_COOLDOWN, function()
			prompt.Enabled = true
		end)
	end)
end

-- ── Wire up the world ─────────────────────────────────────────────────────────
local function setupDealer(dealer)
	if not (dealer:IsA("Model") or dealer:IsA("BasePart")) then return end
	local dealerType = dealer:GetAttribute("DealerType")
	if dealerType == "Buy" then
		setupBuyDealer(dealer)
	elseif dealerType == "Sell" then
		setupSellDealer(dealer)
	elseif dealerType == "Gear" then
		setupGearDealer(dealer)
	end
end

local dealersFolder = Workspace:WaitForChild("Dealers", 30)
if dealersFolder then
	for _, dealer in ipairs(dealersFolder:GetChildren()) do
		task.spawn(setupDealer, dealer)
	end
	dealersFolder.ChildAdded:Connect(function(child)
		task.wait(0.1) -- let attributes replicate first
		setupDealer(child)
	end)
else
	warn("BuySellScript: Workspace.Dealers folder not found.")
end

local cratesFolder = Workspace:WaitForChild("Crates", 30)
if cratesFolder then
	for _, crate in ipairs(cratesFolder:GetChildren()) do
		task.spawn(setupCrate, crate)
	end
	cratesFolder.ChildAdded:Connect(setupCrate)
end

-- ── GetPrices remote (HUD market panel) ───────────────────────────────────────
Remotes.GetPrices.OnServerInvoke = function(_player)
	return PriceModule.GetAllPrices()
end
