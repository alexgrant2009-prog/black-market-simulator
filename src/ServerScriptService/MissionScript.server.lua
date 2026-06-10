-- MissionScript
-- Place as Script inside ServerScriptService
-- The mission board in the hideout: accept the next job in the chain, or
-- check your current objective. Progress/rewards are handled by MissionModule,
-- fed by BuySellScript (sells/steals) and PoliceScript (wanted/raids).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace         = game:GetService("Workspace")

local Remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
	or error("MissionScript: Remotes folder not found.")

local Modules = ReplicatedStorage:WaitForChild("Modules", 30)
	or error("MissionScript: Modules folder not found.")
local MissionModule = require(Modules:WaitForChild("MissionModule"))

local function notify(player, message)
	Remotes.Notify:FireClient(player, message)
end

local function setupMissionBoard(board)
	local promptName = "MissionPrompt"
	if board:FindFirstChild(promptName, true) then return end
	local part = board:IsA("Model")
		and (board.PrimaryPart or board:FindFirstChildWhichIsA("BasePart"))
		or board
	if not part then return end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = promptName
	prompt.ActionText = "Check jobs"
	prompt.ObjectText = "Mission Board"
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 8
	prompt.Parent = part

	prompt.Triggered:Connect(function(player)
		local active, progress = MissionModule.GetActive(player)
		if active then
			local target = active.goal.count or 1
			notify(player, ("CURRENT JOB — %s: %s (%d/%d)")
				:format(active.name, active.desc, progress, target))
			return
		end

		local mission, reason = MissionModule.Accept(player)
		if mission then
			notify(player, ("NEW JOB — %s: %s  Reward: $%d + %d rep")
				:format(mission.name, mission.desc, mission.rewardCash, mission.rewardRep))
		else
			notify(player, reason)
		end
	end)
end

local hideoutsFolder = Workspace:WaitForChild("Hideouts", 30)
if hideoutsFolder then
	local function trySetup(child)
		local board = child:FindFirstChild("MissionBoard", true)
			or (child.Name == "MissionBoard" and child)
		if board then setupMissionBoard(board) end
	end
	for _, child in ipairs(hideoutsFolder:GetChildren()) do
		trySetup(child)
	end
	hideoutsFolder.ChildAdded:Connect(trySetup)
end
