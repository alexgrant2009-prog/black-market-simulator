-- LeaderboardScript
-- Place as Script inside ServerScriptService
-- Global cross-server leaderboards (richest player, top reputation) using
-- OrderedDataStores. Falls back to empty boards in Studio without API access.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService  = game:GetService("DataStoreService")

local Remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
	or error("LeaderboardScript: Remotes folder not found.")

local UPDATE_INTERVAL  = 120 -- push player scores this often
local REFRESH_INTERVAL = 60  -- re-fetch the top-10 cache this often
local TOP_N = 10

local stores = {}
pcall(function()
	stores.Cash = DataStoreService:GetOrderedDataStore("BMS_Richest")
	stores.Rep  = DataStoreService:GetOrderedDataStore("BMS_TopRep")
end)

-- Cached top lists: { Cash = { {name, value}, ... }, Rep = { ... } }
local cache = { Cash = {}, Rep = {} }

local function pushScores(player)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then return end
	local values = {
		Cash = ls:FindFirstChild("Cash"),
		Rep  = ls:FindFirstChild("Reputation"),
	}
	for kind, stat in pairs(values) do
		if stores[kind] and stat then
			pcall(function()
				stores[kind]:SetAsync(tostring(player.UserId), stat.Value)
			end)
		end
	end
end

local function refreshCache()
	for kind, store in pairs(stores) do
		pcall(function()
			local pages = store:GetSortedAsync(false, TOP_N)
			local top = {}
			for _, entry in ipairs(pages:GetCurrentPage()) do
				local name = "Unknown"
				pcall(function()
					name = Players:GetNameFromUserIdAsync(tonumber(entry.key))
				end)
				table.insert(top, { name = name, value = entry.value })
			end
			cache[kind] = top
		end)
	end
end

task.spawn(function()
	while true do
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(pushScores, player)
		end
		task.wait(UPDATE_INTERVAL)
	end
end)

task.spawn(function()
	while true do
		refreshCache()
		task.wait(REFRESH_INTERVAL)
	end
end)

Players.PlayerRemoving:Connect(pushScores)

-- kind: "Cash" or "Rep"
Remotes.GetLeaderboard.OnServerInvoke = function(_player, kind)
	return cache[kind] or {}
end
