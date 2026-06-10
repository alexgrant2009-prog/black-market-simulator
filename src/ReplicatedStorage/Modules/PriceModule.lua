-- PriceModule
-- Place as ModuleScript inside ReplicatedStorage/Modules
-- Dynamic economy: supply from player sales depresses prices, demand and
-- market events push them around, and district fences pay different rates.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GameConfig"))

local PriceModule = {}

-- Supply units accumulated by player sales. Higher supply → lower sell price.
local supply = {}
for _, item in ipairs(GameConfig.ItemOrder) do
	supply[item] = 0
end

-- Each supply unit shaves 2% off the base sell price.
local SUPPLY_PRICE_IMPACT = 0.02
local DECAY_PER_TICK = 1
local DECAY_INTERVAL = 30  -- seconds
local MIN_SELL_RATIO = 0.4 -- sell price never drops below 40% of base

-- The active market event, set by EconomyScript. nil when the market is calm.
-- Shape: { id, name, desc, item?, buyMult?, sellMult?, itemBuyMult?,
--          itemSellMult?, sellMultItems?, detectionMult?, endsAt }
local activeEvent = nil

function PriceModule.SetEvent(event)
	activeEvent = event
end

function PriceModule.GetEvent()
	if activeEvent and activeEvent.endsAt and os.clock() > activeEvent.endsAt then
		activeEvent = nil
	end
	return activeEvent
end

-- Extra police detection pressure from events like PoliceLockdown.
function PriceModule.GetEventDetectionMultiplier()
	local event = PriceModule.GetEvent()
	return (event and event.detectionMult) or 1.0
end

local function eventBuyMultiplier(itemName)
	local event = PriceModule.GetEvent()
	if not event then return 1.0 end
	local mult = event.buyMult or 1.0
	if event.item == itemName and event.itemBuyMult then
		mult = mult * event.itemBuyMult
	end
	return mult
end

local function eventSellMultiplier(itemName)
	local event = PriceModule.GetEvent()
	if not event then return 1.0 end
	local mult = event.sellMult or 1.0
	if event.item == itemName and event.itemSellMult then
		mult = mult * event.itemSellMult
	end
	if event.sellMultItems and event.sellMultItems[itemName] then
		mult = mult * event.sellMultItems[itemName]
	end
	return mult
end

function PriceModule.GetBuyPrice(itemName)
	local cfg = GameConfig.Items[itemName]
	if not cfg then return 0 end
	return math.floor(cfg.buy * eventBuyMultiplier(itemName))
end

-- districtMultiplier: the fence's payout rate (1.0 if omitted, e.g. for the HUD).
function PriceModule.GetSellPrice(itemName, districtMultiplier)
	local cfg = GameConfig.Items[itemName]
	if not cfg then return 0 end

	local base = cfg.sell * cfg.demand
	local depressed = base * (1 - supply[itemName] * SUPPLY_PRICE_IMPACT)
	local floor = base * MIN_SELL_RATIO
	local price = math.max(depressed, floor)

	price = price * eventSellMultiplier(itemName) * (districtMultiplier or 1.0)
	return math.floor(price)
end

-- Called when a player sells `amount` of an item: floods the market a little.
function PriceModule.RecordSale(itemName, amount)
	if supply[itemName] ~= nil then
		supply[itemName] = supply[itemName] + amount
	end
end

-- Snapshot of current prices for all items (base-rate fence).
function PriceModule.GetAllPrices()
	local result = {}
	for _, name in ipairs(GameConfig.ItemOrder) do
		result[name] = {
			buy  = PriceModule.GetBuyPrice(name),
			sell = PriceModule.GetSellPrice(name),
		}
	end
	return result
end

-- Start the supply decay loop (call once from a server Script).
function PriceModule.StartDecay()
	task.spawn(function()
		while true do
			task.wait(DECAY_INTERVAL)
			for name in pairs(supply) do
				supply[name] = math.max(0, supply[name] - DECAY_PER_TICK)
			end
		end
	end)
end

return PriceModule
