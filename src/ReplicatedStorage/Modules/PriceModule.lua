-- PriceModule
-- Place as ModuleScript inside ReplicatedStorage/Modules
-- Tracks dynamic buy/sell prices. Supply increases when players sell;
-- prices decay back to base over time.

local PriceModule = {}

-- Base prices are the equilibrium the market tends toward.
local BASE = {
	FakeID      = { buy = 150,  sell = 250  },
	StolenTech  = { buy = 400,  sell = 650  },
	RareMedicine= { buy = 700,  sell = 1100 },
}

-- Supply units accumulated by player sales. Higher supply → lower sell price.
local supply = {
	FakeID       = 0,
	StolenTech   = 0,
	RareMedicine = 0,
}

-- How much each supply unit depresses the sell price (in Robux equivalent cash).
local SUPPLY_PRICE_IMPACT = 10

-- How many supply units decay per tick.
local DECAY_PER_TICK = 1
local DECAY_INTERVAL = 30 -- seconds

-- Minimum sell price is 50 % of base to keep the market playable.
local MIN_SELL_RATIO = 0.5

function PriceModule.GetBuyPrice(itemName)
	return BASE[itemName] and BASE[itemName].buy or 0
end

function PriceModule.GetSellPrice(itemName)
	local base = BASE[itemName]
	if not base then return 0 end
	local depressed = base.sell - supply[itemName] * SUPPLY_PRICE_IMPACT
	local floor = math.floor(base.sell * MIN_SELL_RATIO)
	return math.max(depressed, floor)
end

-- Called when a player sells `amount` of an item.
function PriceModule.RecordSale(itemName, amount)
	if supply[itemName] ~= nil then
		supply[itemName] = supply[itemName] + amount
	end
end

-- Returns a snapshot of current prices for all items.
function PriceModule.GetAllPrices()
	local result = {}
	for name in pairs(BASE) do
		result[name] = {
			buy  = PriceModule.GetBuyPrice(name),
			sell = PriceModule.GetSellPrice(name),
		}
	end
	return result
end

-- Start the decay loop (call once from a server Script, not from a LocalScript).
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
