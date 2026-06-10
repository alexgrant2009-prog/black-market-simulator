-- PoliceScript
-- Place as Script inside ServerScriptService
-- The full heat system:
--   wanted 1 — police notice you (passive detection raises it further)
--   wanted 2 — reinforcement patrols spawn
--   wanted 3 — checkpoints go active
--   wanted 4 — police actively chase you
--   wanted 5 — city lockdown: every unit converges; hiding too long risks a raid
-- Plus: undercover officers, busts (confiscation + fine + jail), smoke bombs,
-- hideout raids, and wanted decay (faster with a Hacker or while laying low).

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace         = game:GetService("Workspace")
local PathfindingService = game:GetService("PathfindingService")

local Remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
	or error("PoliceScript: Remotes folder not found.")

local Modules = ReplicatedStorage:WaitForChild("Modules", 30)
	or error("PoliceScript: Modules folder not found.")
local GameConfig      = require(Modules:WaitForChild("GameConfig"))
local InventoryModule = require(Modules:WaitForChild("InventoryModule"))
local UpgradeModule   = require(Modules:WaitForChild("UpgradeModule"))
local WorkerModule    = require(Modules:WaitForChild("WorkerModule"))
local VehicleModule   = require(Modules:WaitForChild("VehicleModule"))
local GearModule      = require(Modules:WaitForChild("GearModule"))
local MissionModule   = require(Modules:WaitForChild("MissionModule"))
local WorldUtil       = require(Modules:WaitForChild("WorldUtil"))
local PriceModule     = require(Modules:WaitForChild("PriceModule"))

local CFG = GameConfig.Police

-- ── Per-player state ──────────────────────────────────────────────────────────
local jailedUntil      = {} -- [player] = os.clock() release time
local smokeImmuneUntil = {} -- [player] = os.clock() detection immunity end
local lastWantedDecay  = {} -- [player] = os.clock() of last decay tick
local hideoutHotSince  = {} -- [player] = os.clock() they started hiding at wanted 5

Players.PlayerRemoving:Connect(function(player)
	jailedUntil[player]      = nil
	smokeImmuneUntil[player] = nil
	lastWantedDecay[player]  = nil
	hideoutHotSince[player]  = nil
end)

-- ── Helpers ───────────────────────────────────────────────────────────────────
local function notify(player, message)
	Remotes.Notify:FireClient(player, message)
end

local function getWanted(player)
	local ls = player:FindFirstChild("leaderstats")
	return ls and ls:FindFirstChild("WantedLevel")
end

local WANTED_MESSAGES = {
	[1] = "Police have noticed you...",
	[2] = "Reinforcement patrols are rolling out. (Wanted 2)",
	[3] = "Checkpoints are going up across the city! (Wanted 3)",
	[4] = "POLICE ARE CHASING YOU! (Wanted 4)",
	[5] = "CITY LOCKDOWN — every unit is after you! (Wanted 5)",
}

local function setWanted(player, value)
	local wl = getWanted(player)
	if not wl then return end
	value = math.clamp(value, 0, CFG.LOCKDOWN_WANTED_LEVEL)
	local old = wl.Value
	if value == old then return end
	wl.Value = value
	if value > old and WANTED_MESSAGES[value] then
		notify(player, WANTED_MESSAGES[value])
	end
	MissionModule.RecordProgress(player, "wantedChanged", { level = value })
end

local function addWanted(player, amount)
	local wl = getWanted(player)
	if wl then
		setWanted(player, wl.Value + amount)
	end
end

local function isJailed(player)
	return jailedUntil[player] ~= nil and os.clock() < jailedUntil[player]
end

local function isSmokeImmune(player)
	return smokeImmuneUntil[player] ~= nil and os.clock() < smokeImmuneUntil[player]
end

-- Combined detection multiplier: upgrades, gear, vehicle, and market events.
local function getDetectionMultiplier(player)
	local mult = UpgradeModule.GetDetectionMultiplier(player)
		* GearModule.GetDetectionMultiplier(player)
		* VehicleModule.GetSuspicion(player)
		* PriceModule.GetEventDetectionMultiplier()
	return math.clamp(mult, 0.1, 2.0)
end

-- A player is detectable if: alive, not jailed, not smoke-immune,
-- not in the hideout, and carrying illegal goods.
local function isDetectable(player)
	if isJailed(player) or isSmokeImmune(player) then return false end
	local character = player.Character
	if not character then return false end
	if WorldUtil.IsInHideout(character) then return false end
	return InventoryModule.HasIllegalItems(player)
end

local function getHRP(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

-- The player every unit converges on during a lockdown, if any.
local function getLockdownTarget()
	for _, player in ipairs(Players:GetPlayers()) do
		local wl = getWanted(player)
		if wl and wl.Value >= CFG.LOCKDOWN_WANTED_LEVEL and not isJailed(player) then
			local character = player.Character
			if character and not WorldUtil.IsInHideout(character) then
				return player
			end
		end
	end
	return nil
end

-- ── Busting ───────────────────────────────────────────────────────────────────
local function bustPlayer(player)
	local character = player.Character
	if not character or WorldUtil.IsInHideout(character) or isJailed(player) then return end

	local ls   = player:FindFirstChild("leaderstats")
	local cash = ls and ls:FindFirstChild("Cash")
	local rep  = ls and ls:FindFirstChild("Reputation")

	local confiscated = InventoryModule.ClearIllegalItems(player)
	local itemCount = 0
	for _, amt in pairs(confiscated) do
		itemCount = itemCount + amt
	end
	local fine = itemCount * CFG.FINE_PER_ITEM

	if cash then cash.Value = math.max(0, cash.Value - fine) end
	if rep  then rep.Value  = math.max(0, rep.Value - CFG.REP_LOSS_ON_BUST) end
	setWanted(player, 0)

	-- Off to jail.
	jailedUntil[player] = os.clock() + CFG.JAIL_TIME
	local jailSpawn = Workspace:FindFirstChild("JailSpawn", true)
	local hrp = getHRP(player)
	if jailSpawn and hrp then
		hrp.CFrame = jailSpawn.CFrame + Vector3.new(0, 3, 0)
	end

	notify(player, ("BUSTED! Lost %d items, fined $%d, -%d rep. Jailed for %ds.")
		:format(itemCount, fine, CFG.REP_LOSS_ON_BUST, CFG.JAIL_TIME))

	task.delay(CFG.JAIL_TIME, function()
		if not player.Parent then return end
		jailedUntil[player] = nil
		local spawnPoint = Workspace:FindFirstChildOfClass("SpawnLocation")
		local releaseHRP = getHRP(player)
		if spawnPoint and releaseHRP then
			releaseHRP.CFrame = spawnPoint.CFrame + Vector3.new(0, 3, 0)
		end
		notify(player, "You're out. Stay sharp.")
	end)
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
	table.sort(pts, function(a, b) return a.Name < b.Name end)
	return pts
end

-- ── Officer AI ────────────────────────────────────────────────────────────────
local function startPoliceAI(policeModel)
	local humanoid = policeModel:FindFirstChildOfClass("Humanoid")
	local hrp      = policeModel:FindFirstChild("HumanoidRootPart")
	if not humanoid or not hrp then
		warn("PoliceScript: " .. policeModel.Name .. " is missing Humanoid or HumanoidRootPart.")
		return
	end

	humanoid.WalkSpeed = CFG.PATROL_SPEED

	local waypoints = getWaypoints()
	local wpIndex   = math.random(1, math.max(1, #waypoints))
	local chaseTarget = nil

	local function moveTo(targetPos)
		local path = PathfindingService:CreatePath({
			AgentRadius  = 2,
			AgentHeight  = 5,
			AgentCanJump = true,
		})
		local ok = pcall(function()
			path:ComputeAsync(hrp.Position, targetPos)
		end)
		if not ok or path.Status ~= Enum.PathStatus.Success then
			humanoid:MoveTo(targetPos)
			return
		end
		for _, node in ipairs(path:GetWaypoints()) do
			if node.Action == Enum.PathWaypointAction.Jump then
				humanoid.Jump = true
			end
			humanoid:MoveTo(node.Position)
			local reached = humanoid.MoveToFinished:Wait()
			if not reached then break end
		end
	end

	task.spawn(function()
		while policeModel.Parent do
			-- ── Detection sweep: raise wanted on nearby smugglers ──────────
			for _, player in ipairs(Players:GetPlayers()) do
				if isDetectable(player) then
					local playerHRP = getHRP(player)
					if playerHRP then
						local dist = (hrp.Position - playerHRP.Position).Magnitude
						if dist <= CFG.DETECT_RADIUS then
							-- Riskier cargo draws more heat; gear/vehicles/upgrades reduce it.
							local risk = InventoryModule.GetCarriedRisk(player)
							local chance = (0.4 + risk * 0.15) * getDetectionMultiplier(player)
							if math.random() < chance then
								addWanted(player, 1)
							end
						end
					end
				end
			end

			-- ── Pick a chase target ────────────────────────────────────────
			local lockdownTarget = getLockdownTarget()
			if lockdownTarget then
				chaseTarget = lockdownTarget
			else
				-- Validate or find a wanted-4 target nearby.
				local valid = chaseTarget
					and chaseTarget.Parent
					and not isJailed(chaseTarget)
					and (getWanted(chaseTarget) and getWanted(chaseTarget).Value >= CFG.CHASE_WANTED_LEVEL)
					and chaseTarget.Character
					and not WorldUtil.IsInHideout(chaseTarget.Character)
				if not valid then
					chaseTarget = nil
					local closest = math.huge
					for _, player in ipairs(Players:GetPlayers()) do
						local wl = getWanted(player)
						if wl and wl.Value >= CFG.CHASE_WANTED_LEVEL
							and not isJailed(player) and not isSmokeImmune(player) then
							local character = player.Character
							local playerHRP = getHRP(player)
							if character and playerHRP and not WorldUtil.IsInHideout(character) then
								local dist = (hrp.Position - playerHRP.Position).Magnitude
								if dist < 80 and dist < closest then
									closest = dist
									chaseTarget = player
								end
							end
						end
					end
				end
			end

			-- ── Chase or patrol ────────────────────────────────────────────
			if chaseTarget then
				local targetHRP = getHRP(chaseTarget)
				local character = chaseTarget.Character
				if targetHRP and character and not WorldUtil.IsInHideout(character)
					and not isSmokeImmune(chaseTarget) then
					local speed = CFG.CHASE_SPEED * GearModule.GetChaseSpeedMultiplier(chaseTarget)
					if lockdownTarget == chaseTarget then
						speed = speed + CFG.LOCKDOWN_SPEED_BONUS
					end
					humanoid.WalkSpeed = speed

					local dist = (hrp.Position - targetHRP.Position).Magnitude
					if dist <= CFG.CATCH_RADIUS then
						bustPlayer(chaseTarget)
						chaseTarget = nil
						humanoid.WalkSpeed = CFG.PATROL_SPEED
					else
						humanoid:MoveTo(targetHRP.Position)
					end
					task.wait(0.5) -- tight loop while chasing
					continue
				else
					chaseTarget = nil
					humanoid.WalkSpeed = CFG.PATROL_SPEED
				end
			else
				humanoid.WalkSpeed = CFG.PATROL_SPEED
				if #waypoints > 0 then
					local wp = waypoints[wpIndex]
					moveTo(wp.Position)
					wpIndex = (wpIndex % #waypoints) + 1
				end
			end

			task.wait(CFG.DETECT_TICK)
		end
	end)
end

-- ── Undercover officers ───────────────────────────────────────────────────────
-- Civilians wander the city. Linger near one with illegal goods and they'll
-- make you, blow their cover, and join the chase as a regular officer.
local function startUndercoverAI(civModel)
	local humanoid = civModel:FindFirstChildOfClass("Humanoid")
	local hrp      = civModel:FindFirstChild("HumanoidRootPart")
	if not humanoid or not hrp then return end

	humanoid.WalkSpeed = 8
	local suspicion = {} -- [player] = consecutive close ticks

	task.spawn(function()
		local waypoints = getWaypoints()
		while civModel.Parent and not civModel:GetAttribute("Revealed") do
			-- Wander somewhere new occasionally.
			if #waypoints > 0 and math.random() < 0.3 then
				humanoid:MoveTo(waypoints[math.random(#waypoints)].Position)
			end

			for _, player in ipairs(Players:GetPlayers()) do
				local playerHRP = getHRP(player)
				if playerHRP and isDetectable(player)
					and (hrp.Position - playerHRP.Position).Magnitude <= CFG.UNDERCOVER_RADIUS then
					suspicion[player] = (suspicion[player] or 0) + 1
					if suspicion[player] >= 2 then
						-- Cover blown.
						civModel:SetAttribute("Revealed", true)
						addWanted(player, 2)
						notify(player, "That civilian was an UNDERCOVER COP! (+2 wanted)")
						for _, part in ipairs(civModel:GetDescendants()) do
							if part:IsA("BasePart") then
								part.Color = Color3.fromRGB(25, 60, 140)
							end
						end
						civModel.Name = "Police_Undercover"
						startPoliceAI(civModel)
						return
					end
				else
					suspicion[player] = nil
				end
			end

			task.wait(CFG.DETECT_TICK)
		end
	end)
end

-- ── Checkpoints (active at wanted 3+) ────────────────────────────────────────
task.spawn(function()
	local lastHit = {} -- [player.UserId .. checkpointName] = os.clock()
	while true do
		task.wait(2)
		local folder = Workspace:FindFirstChild("Checkpoints")
		if not folder then continue end

		for _, player in ipairs(Players:GetPlayers()) do
			local wl = getWanted(player)
			if not wl or wl.Value < CFG.CHECKPOINT_LEVEL then continue end
			if not isDetectable(player) then continue end
			local playerHRP = getHRP(player)
			if not playerHRP then continue end

			for _, checkpoint in ipairs(folder:GetChildren()) do
				if checkpoint:IsA("BasePart") then
					local dist = (checkpoint.Position - playerHRP.Position).Magnitude
					local key = player.UserId .. checkpoint.Name
					if dist <= CFG.CHECKPOINT_RADIUS
						and os.clock() - (lastHit[key] or 0) > 10 then
						lastHit[key] = os.clock()
						if GearModule.RollCheckpointPass(player) then
							notify(player, "Fake License worked — the checkpoint waves you through.")
						else
							addWanted(player, 1)
							notify(player, "Checkpoint spotted your cargo! (+1 wanted)")
						end
					end
				end
			end
		end
	end
end)

-- ── Wanted decay (faster with Hacker, much faster laying low in hideout) ─────
task.spawn(function()
	while true do
		task.wait(1)
		local now = os.clock()
		for _, player in ipairs(Players:GetPlayers()) do
			local wl = getWanted(player)
			if wl and wl.Value > 0 and not isJailed(player) then
				local character = player.Character
				local interval
				if character and WorldUtil.IsInHideout(character) then
					interval = CFG.HIDEOUT_DECAY_INTERVAL
				else
					interval = CFG.WANTED_DECAY_INTERVAL / WorkerModule.GetWantedDecayMultiplier(player)
				end
				-- Heat doesn't cool in the hideout at wanted 5 — they know where you are.
				if wl.Value >= CFG.LOCKDOWN_WANTED_LEVEL
					and character and WorldUtil.IsInHideout(character) then
					continue
				end
				if now - (lastWantedDecay[player] or 0) >= interval then
					lastWantedDecay[player] = now
					setWanted(player, wl.Value - 1)
				end
			end
		end
	end
end)

-- ── Hideout raids (hide at wanted 5 and they'll come knocking) ────────────────
task.spawn(function()
	while true do
		task.wait(2)
		for _, player in ipairs(Players:GetPlayers()) do
			local wl = getWanted(player)
			local character = player.Character
			local hiding = wl and wl.Value >= CFG.LOCKDOWN_WANTED_LEVEL
				and character and WorldUtil.IsInHideout(character)

			if hiding then
				if not hideoutHotSince[player] then
					hideoutHotSince[player] = os.clock()
					notify(player, "Police know you're holed up — they're prepping a RAID!")
				elseif os.clock() - hideoutHotSince[player] >= CFG.RAID_DELAY then
					hideoutHotSince[player] = nil

					if WorkerModule.Has(player, "Guard") then
						notify(player, "Your Guard turned the raid away. That was close.")
						MissionModule.RecordProgress(player, "raidSurvived", {})
						setWanted(player, 3)
					elseif math.random() < UpgradeModule.GetRaidChanceMultiplier(player) then
						local lost = InventoryModule.RaidVault(player, CFG.RAID_VAULT_LOSS)
						notify(player, ("RAIDED! Police seized %d items from your vault."):format(lost))
						setWanted(player, 3)
					else
						notify(player, "Your cameras spotted the raid team — they backed off.")
						MissionModule.RecordProgress(player, "raidSurvived", {})
						setWanted(player, 3)
					end
				end
			else
				hideoutHotSince[player] = nil
			end
		end
	end
end)

-- ── Reinforcement patrols at wanted 2+ ────────────────────────────────────────
local patrolTemplate = nil
local extraPatrols = {}

task.spawn(function()
	while true do
		task.wait(5)
		if not patrolTemplate then continue end

		local maxWanted = 0
		for _, player in ipairs(Players:GetPlayers()) do
			local wl = getWanted(player)
			if wl and wl.Value > maxWanted then
				maxWanted = wl.Value
			end
		end

		-- Clean up despawned references.
		for i = #extraPatrols, 1, -1 do
			if not extraPatrols[i].Parent then
				table.remove(extraPatrols, i)
			end
		end

		if maxWanted >= CFG.EXTRA_PATROL_LEVEL then
			while #extraPatrols < CFG.MAX_EXTRA_PATROLS do
				local clone = patrolTemplate:Clone()
				clone.Name = "Police_Backup" .. (#extraPatrols + 1)
				local spawnAt = Workspace:FindFirstChild("JailSpawn", true)
				if spawnAt and clone:FindFirstChild("HumanoidRootPart") then
					clone.HumanoidRootPart.CFrame = spawnAt.CFrame + Vector3.new(math.random(-8, 8), 3, math.random(-8, 8))
				end
				clone.Parent = Workspace:FindFirstChild("NPCs") or Workspace
				table.insert(extraPatrols, clone)
				startPoliceAI(clone)
			end
		elseif maxWanted == 0 then
			for _, clone in ipairs(extraPatrols) do
				clone:Destroy()
			end
			table.clear(extraPatrols)
		end
	end
end)

-- ── Smoke bomb (G key on the HUD) ─────────────────────────────────────────────
Remotes.UseSmokeBomb.OnServerEvent:Connect(function(player)
	if isJailed(player) then return end
	if not GearModule.ConsumeOne(player, "SmokeBomb") then
		notify(player, "No smoke bombs left! Buy more at the gear shop.")
		return
	end
	smokeImmuneUntil[player] = os.clock() + 10
	addWanted(player, -2)
	notify(player, "FWOOSH — you vanish in the smoke. (-2 wanted, 10s untrackable)")
end)

-- ── Boot all NPCs ─────────────────────────────────────────────────────────────
-- Models named Police* are officers; models named Civilian* are undercover.
local NPCsFolder = Workspace:WaitForChild("NPCs", 30)
if NPCsFolder then
	local function tryAddNPC(child)
		if not child:IsA("Model") then return end
		child:WaitForChild("HumanoidRootPart", 5)
		if child.Name:sub(1, 6) == "Police" then
			if not patrolTemplate then
				local clone = child:Clone()
				patrolTemplate = clone
			end
			startPoliceAI(child)
		elseif child.Name:sub(1, 8) == "Civilian" then
			startUndercoverAI(child)
		end
	end

	for _, child in ipairs(NPCsFolder:GetChildren()) do
		task.spawn(tryAddNPC, child)
	end
	NPCsFolder.ChildAdded:Connect(function(child)
		-- Skip our own backup clones (already running their AI).
		if child.Name:sub(1, 13) ~= "Police_Backup" then
			task.spawn(tryAddNPC, child)
		end
	end)
else
	warn("PoliceScript: Workspace.NPCs folder not found.")
end
