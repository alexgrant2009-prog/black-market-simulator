-- PoliceScript
-- Place as Script inside ServerScriptService
-- Controls police NPCs: patrol between waypoints, detect players carrying
-- illegal items, escalate WantedLevel, chase, and bust.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace         = game:GetService("Workspace")
local PathfindingService = game:GetService("PathfindingService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local InventoryModule = require(Modules:WaitForChild("InventoryModule"))
local UpgradeModule   = require(Modules:WaitForChild("UpgradeModule"))

-- ── Tunables ──────────────────────────────────────────────────────────────────
local DETECT_RADIUS        = 25   -- studs: passive detection range
local CHASE_RADIUS         = 40   -- studs: active chase range when WantedLevel >= 5
local CATCH_RADIUS         = 5    -- studs: close enough to bust the player
local WANTED_PER_TICK      = 1    -- how much WantedLevel rises per detection tick
local WANTED_CHASE_LEVEL   = 5    -- WantedLevel that triggers active chase
local WANTED_DECAY_INTERVAL= 20   -- seconds between passive WantedLevel decay
local WANTED_DECAY_AMOUNT  = 1
local FINE_PER_ITEM        = 200  -- cash deducted per confiscated item
local POLICE_WALK_SPEED    = 14
local POLICE_CHASE_SPEED   = 20
local PATROL_WAIT          = 3    -- seconds to wait at each waypoint
local DETECT_TICK          = 3    -- seconds between detection sweeps

-- ── Hideout safe zone ─────────────────────────────────────────────────────────
-- Any Part named "HideoutZone" in the Hideouts folder is treated as a safe zone.
-- Police will not enter or bust players who are inside it.

local function isInHideout(character)
	local hideoutsFolder = Workspace:FindFirstChild("Hideouts")
	if not hideoutsFolder then return false end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end
	for _, zone in ipairs(hideoutsFolder:GetDescendants()) do
		if zone:IsA("BasePart") and zone.Name == "HideoutZone" then
			local rel = zone.CFrame:PointToObjectSpace(hrp.Position)
			local half = zone.Size * 0.5
			if math.abs(rel.X) <= half.X
				and math.abs(rel.Y) <= half.Y + 5  -- generous vertical check
				and math.abs(rel.Z) <= half.Z then
				return true
			end
		end
	end
	return false
end

-- ── Waypoints ─────────────────────────────────────────────────────────────────
local function getWaypoints()
	local folder = Workspace:FindFirstChild("PoliceWaypoints")
	if not folder then return {} end
	local pts = {}
	for _, part in ipairs(folder:GetChildren()) do
		if part:IsA("BasePart") then
			table.insert(pts, part)
		end
	end
	-- Sort by name so designers can order them: Waypoint1, Waypoint2 …
	table.sort(pts, function(a, b) return a.Name < b.Name end)
	return pts
end

-- ── Single police NPC controller ─────────────────────────────────────────────
local function startPoliceAI(policeModel)
	local humanoid = policeModel:FindFirstChildOfClass("Humanoid")
	local hrp      = policeModel:FindFirstChild("HumanoidRootPart")
	if not humanoid or not hrp then
		warn("PoliceScript: " .. policeModel.Name .. " is missing Humanoid or HumanoidRootPart.")
		return
	end

	humanoid.WalkSpeed = POLICE_WALK_SPEED

	local waypoints  = getWaypoints()
	local wpIndex    = 1
	local chaseTarget: Player? = nil   -- the player currently being chased

	-- Pathfinding move helper
	local function moveTo(targetPos)
		local path = PathfindingService:CreatePath({
			AgentRadius    = 2,
			AgentHeight    = 5,
			AgentCanJump   = true,
		})
		local ok, err = pcall(function()
			path:ComputeAsync(hrp.Position, targetPos)
		end)
		if not ok or path.Status ~= Enum.PathStatus.Success then
			-- Fallback: direct movement
			humanoid:MoveTo(targetPos)
			return
		end
		local nodes = path:GetWaypoints()
		for _, node in ipairs(nodes) do
			if node.Action == Enum.PathWaypointAction.Jump then
				humanoid.Jump = true
			end
			humanoid:MoveTo(node.Position)
			local reached = humanoid.MoveToFinished:Wait()
			if not reached then break end
		end
	end

	-- Bust a player who is within CATCH_RADIUS
	local function bustPlayer(player)
		local character = player.Character
		if not character then return end
		if isInHideout(character) then return end

		local ls   = player:FindFirstChild("leaderstats")
		local cash = ls and ls:FindFirstChild("Cash")
		local wl   = ls and ls:FindFirstChild("WantedLevel")

		local confiscated = InventoryModule.ClearIllegalItems(player)
		local fine = 0
		for _, amt in pairs(confiscated) do
			fine = fine + amt * FINE_PER_ITEM
		end

		if cash then
			cash.Value = math.max(0, cash.Value - fine)
		end
		if wl then
			wl.Value = 0
		end

		-- Teleport player back to a safe spawn area (or just reset)
		local spawn = Workspace:FindFirstChildOfClass("SpawnLocation")
		if spawn and character:FindFirstChild("HumanoidRootPart") then
			character.HumanoidRootPart.CFrame = spawn.CFrame + Vector3.new(0, 3, 0)
		end

		chaseTarget = nil
		humanoid.WalkSpeed = POLICE_WALK_SPEED
	end

	-- Main loop
	task.spawn(function()
		while true do
			-- ── Detection sweep ────────────────────────────────────────────
			local nearbyTarget: Player? = nil
			local closestDist = math.huge

			for _, player in ipairs(Players:GetPlayers()) do
				local character = player.Character
				if not character then continue end
				if isInHideout(character) then continue end

				local playerHRP = character:FindFirstChild("HumanoidRootPart")
				if not playerHRP then continue end

				local dist = (hrp.Position - playerHRP.Position).Magnitude

				if dist <= DETECT_RADIUS and InventoryModule.HasIllegalItems(player) then
					-- Check Security upgrade dampening
					local multi = UpgradeModule.GetSecurityMultiplier(player)
					-- multi 1.0 = full detection, multi 0.5 = 50 % chance
					if math.random() <= multi then
						local ls = player:FindFirstChild("leaderstats")
						local wl = ls and ls:FindFirstChild("WantedLevel")
						if wl then
							wl.Value = math.min(WANTED_CHASE_LEVEL, wl.Value + WANTED_PER_TICK)
						end
						if dist < closestDist then
							closestDist  = dist
							nearbyTarget = player
						end
					end
				end
			end

			-- ── Determine chase target ─────────────────────────────────────
			if nearbyTarget then
				local ls = nearbyTarget:FindFirstChild("leaderstats")
				local wl = ls and ls:FindFirstChild("WantedLevel")
				if wl and wl.Value >= WANTED_CHASE_LEVEL then
					chaseTarget = nearbyTarget
				end
			end

			-- ── Chase or patrol ────────────────────────────────────────────
			if chaseTarget then
				local character = chaseTarget.Character
				if character and not isInHideout(character) then
					local targetHRP = character:FindFirstChild("HumanoidRootPart")
					if targetHRP then
						local dist = (hrp.Position - targetHRP.Position).Magnitude
						humanoid.WalkSpeed = POLICE_CHASE_SPEED

						if dist <= CATCH_RADIUS then
							bustPlayer(chaseTarget)
						else
							-- Keep chasing; break out of patrol by moving toward target
							humanoid:MoveTo(targetHRP.Position)
							task.wait(DETECT_TICK)
							continue
						end
					else
						chaseTarget = nil
					end
				else
					chaseTarget = nil
					humanoid.WalkSpeed = POLICE_WALK_SPEED
				end
			else
				-- ── Patrol ────────────────────────────────────────────────
				if #waypoints > 0 then
					local wp = waypoints[wpIndex]
					humanoid.WalkSpeed = POLICE_WALK_SPEED
					moveTo(wp.Position)
					task.wait(PATROL_WAIT)
					wpIndex = (wpIndex % #waypoints) + 1
				else
					task.wait(DETECT_TICK)
				end
			end

			task.wait(DETECT_TICK)
		end
	end)
end

-- ── Wanted level passive decay ────────────────────────────────────────────────
task.spawn(function()
	while true do
		task.wait(WANTED_DECAY_INTERVAL)
		for _, player in ipairs(Players:GetPlayers()) do
			local ls = player:FindFirstChild("leaderstats")
			local wl = ls and ls:FindFirstChild("WantedLevel")
			if wl and wl.Value > 0 then
				wl.Value = math.max(0, wl.Value - WANTED_DECAY_AMOUNT)
			end
		end
	end
end)

-- ── Boot all police NPCs ───────────────────────────────────────────────────────
-- Police models live in Workspace.NPCs. Any model whose name starts with "Police"
-- is treated as a police NPC.

local NPCsFolder = Workspace:WaitForChild("NPCs", 10)
if NPCsFolder then
	local function tryAddPolice(child)
		if child:IsA("Model") and child.Name:sub(1, 6) == "Police" then
			-- Wait until fully loaded
			child:WaitForChild("HumanoidRootPart", 5)
			startPoliceAI(child)
		end
	end

	for _, child in ipairs(NPCsFolder:GetChildren()) do
		task.spawn(tryAddPolice, child)
	end
	NPCsFolder.ChildAdded:Connect(tryAddPolice)
else
	warn("PoliceScript: Workspace.NPCs folder not found.")
end
