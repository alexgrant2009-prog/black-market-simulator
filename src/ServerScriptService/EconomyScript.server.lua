-- EconomyScript
-- Place as Script inside ServerScriptService
-- Fires random market events that shake up prices (and sometimes police
-- pressure) for everyone on the server. Price math lives in PriceModule;
-- this script just schedules events and broadcasts the banner.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
	or error("EconomyScript: Remotes folder not found.")

local Modules = ReplicatedStorage:WaitForChild("Modules", 30)
	or error("EconomyScript: Modules folder not found.")
local GameConfig  = require(Modules:WaitForChild("GameConfig"))
local PriceModule = require(Modules:WaitForChild("PriceModule"))

local function buildEvent(def)
	local event = {
		id            = def.id,
		name          = def.name,
		desc          = def.desc,
		buyMult       = def.buyMult,
		sellMult      = def.sellMult,
		sellMultItems = def.sellMultItems,
		detectionMult = def.detectionMult,
		endsAt        = os.clock() + GameConfig.EVENT_DURATION,
	}
	if def.randomItem then
		local item = GameConfig.ItemOrder[math.random(#GameConfig.ItemOrder)]
		event.item = item
		event.itemBuyMult  = def.itemBuyMult
		event.itemSellMult = def.itemSellMult
		event.desc = def.desc:format(GameConfig.Items[item].displayName)
	end
	return event
end

task.spawn(function()
	while true do
		task.wait(math.random(GameConfig.EVENT_MIN_INTERVAL, GameConfig.EVENT_MAX_INTERVAL))

		local def = GameConfig.MarketEvents[math.random(#GameConfig.MarketEvents)]
		local event = buildEvent(def)
		PriceModule.SetEvent(event)
		Remotes.MarketEvent:FireAllClients({
			name = event.name,
			desc = event.desc,
			duration = GameConfig.EVENT_DURATION,
		})

		task.wait(GameConfig.EVENT_DURATION)
		PriceModule.SetEvent(nil)
		Remotes.MarketEvent:FireAllClients(nil) -- clear the banner
	end
end)
