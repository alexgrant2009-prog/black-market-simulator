-- MissionModule
-- Place as ModuleScript inside ReplicatedStorage/Modules
-- Linear mission chain. Other systems report progress events here
-- (sells, steals, wanted changes, raids) and rewards are paid on completion.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))

local MissionModule = {}

-- { [player] = { completed = { missionId = true }, activeId = string?,
--                progress = number, reachedLevel = boolean } }
local state = {}

local function ensure(player)
	if not state[player] then
		state[player] = { completed = {}, activeId = nil, progress = 0, reachedLevel = false }
	end
end

function MissionModule.Init(player)
	ensure(player)
end

function MissionModule.Remove(player)
	state[player] = nil
end

local function getMissionById(id)
	for _, mission in ipairs(GameConfig.Missions) do
		if mission.id == id then return mission end
	end
	return nil
end

-- The next mission in the chain the player hasn't completed, or nil if done.
function MissionModule.GetNextAvailable(player)
	ensure(player)
	for _, mission in ipairs(GameConfig.Missions) do
		if not state[player].completed[mission.id] then
			return mission
		end
	end
	return nil
end

function MissionModule.GetActive(player)
	ensure(player)
	local s = state[player]
	if not s.activeId then return nil end
	return getMissionById(s.activeId), s.progress
end

-- Accepts the next available mission. Returns the mission, or nil + reason.
function MissionModule.Accept(player)
	ensure(player)
	local s = state[player]
	if s.activeId then
		return nil, "Already on a mission"
	end
	local mission = MissionModule.GetNextAvailable(player)
	if not mission then
		return nil, "No missions left — you run this city"
	end
	s.activeId = mission.id
	s.progress = 0
	s.reachedLevel = false
	return mission
end

local function notify(player, message)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local notifyEvent = remotes and remotes:FindFirstChild("Notify")
	if notifyEvent then
		notifyEvent:FireClient(player, message)
	end
end

local function complete(player, mission)
	local s = state[player]
	s.completed[mission.id] = true
	s.activeId = nil
	s.progress = 0
	s.reachedLevel = false

	local ls = player:FindFirstChild("leaderstats")
	local cash = ls and ls:FindFirstChild("Cash")
	local rep  = ls and ls:FindFirstChild("Reputation")
	if cash then cash.Value = cash.Value + mission.rewardCash end
	if rep  then rep.Value  = rep.Value  + mission.rewardRep  end

	notify(player, ("MISSION COMPLETE: %s  (+$%d, +%d rep)")
		:format(mission.name, mission.rewardCash, mission.rewardRep))
end

-- Progress events. eventType / data:
--   "sell"          { item, district, amount }
--   "steal"         { amount }
--   "wantedChanged" { level }
--   "raidSurvived"  { }
function MissionModule.RecordProgress(player, eventType, data)
	ensure(player)
	local s = state[player]
	if not s.activeId then return end
	local mission = getMissionById(s.activeId)
	if not mission then return end
	local goal = mission.goal
	data = data or {}

	if goal.type == "sell" and eventType == "sell" then
		if goal.item and data.item ~= goal.item then return end
		if goal.district and data.district ~= goal.district then return end
		s.progress = s.progress + (data.amount or 1)
		if s.progress >= goal.count then
			complete(player, mission)
		else
			notify(player, ("Mission: %d/%d sold"):format(s.progress, goal.count))
		end

	elseif goal.type == "steal" and eventType == "steal" then
		s.progress = s.progress + (data.amount or 1)
		if s.progress >= goal.count then
			complete(player, mission)
		else
			notify(player, ("Mission: %d/%d crates cracked"):format(s.progress, goal.count))
		end

	elseif goal.type == "wantedEscape" and eventType == "wantedChanged" then
		local level = data.level or 0
		if not s.reachedLevel and level >= goal.level then
			s.reachedLevel = true
			notify(player, "Mission: heat is on — now lose them completely!")
		elseif s.reachedLevel and level <= 0 then
			complete(player, mission)
		end

	elseif goal.type == "survive" and eventType == "raidSurvived" then
		s.progress = s.progress + 1
		if s.progress >= goal.count then
			complete(player, mission)
		end
	end
end

-- ── Snapshots & persistence ───────────────────────────────────────────────────
function MissionModule.GetState(player)
	ensure(player)
	local s = state[player]
	local mission = s.activeId and getMissionById(s.activeId) or nil
	local completedCount = 0
	for _ in pairs(s.completed) do completedCount = completedCount + 1 end
	return {
		active = mission and {
			id = mission.id, name = mission.name, desc = mission.desc,
			progress = s.progress,
			target = mission.goal.count or 1,
		} or nil,
		completedCount = completedCount,
		totalCount = #GameConfig.Missions,
	}
end

function MissionModule.Serialize(player)
	ensure(player)
	local completed = {}
	for id in pairs(state[player].completed) do
		table.insert(completed, id)
	end
	return { completed = completed }
end

function MissionModule.Load(player, data)
	ensure(player)
	if type(data) ~= "table" then return end
	for _, id in ipairs(data.completed or {}) do
		if getMissionById(id) then
			state[player].completed[id] = true
		end
	end
end

return MissionModule
