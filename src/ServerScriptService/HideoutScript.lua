-- HideoutScript
-- Place as Script inside ServerScriptService
-- Handles the hideout safe zone and upgrade station ProximityPrompts.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace         = game:GetService("Workspace")

local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
	or error("HideoutScript: Remotes folder not found in ReplicatedStorage.")

local Modules = ReplicatedStorage:WaitForChild("Modules", 10)
	or error("HideoutScript: Modules folder not found in ReplicatedStorage.")
local UpgradeModule = require(Modules:WaitForChild("UpgradeModule"))

-- ── Helpers ───────────────────────────────────────────────────────────────────
local function getStats(player)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then return nil, nil end
	return ls:FindFirstChild("Cash"), ls:FindFirstChild("Reputation")
end

local function notify(player, message)
	Remotes.Notify:FireClient(player, message)
end

-- ── Upgrade station setup ─────────────────────────────────────────────────────
-- Expects: Workspace.Hideouts  (Folder)
--          └─ HideoutModel (Model or Part)
--             ├─ HideoutZone  (Part, invisible box — the safe zone)
--             └─ UpgradeStation (Part or Model)
--                ├─ UpgradePrompt_Storage
--                ├─ UpgradePrompt_Security
--                └─ UpgradePrompt_WorkerSpeed

local UPGRADE_NAMES = { "Storage", "Security", "WorkerSpeed" }

local function setupUpgradeStation(station)
	for _, upgradeName in ipairs(UPGRADE_NAMES) do
		local promptName = "UpgradePrompt_" .. upgradeName
		local prompt = station:FindFirstChild(promptName, true)

		if not prompt then
			local part = station:IsA("Model")
				and (station.PrimaryPart or station:FindFirstChildWhichIsA("BasePart"))
				or station
			if part then
				prompt = Instance.new("ProximityPrompt")
				prompt.Name        = promptName
				prompt.ActionText  = "Upgrade " .. upgradeName
				prompt.ObjectText  = "Hideout Station"
				prompt.HoldDuration = 0.8
				prompt.MaxActivationDistance = 8
				prompt.Parent      = part
			end
		end

		if prompt then
			prompt.Triggered:Connect(function(player)
				local cash, _ = getStats(player)
				if not cash then return end

				local cost = UpgradeModule.GetUpgradeCost(player, upgradeName)
				if not cost then
					notify(player, upgradeName .. " is already at max level!")
					return
				end

				local ok, result = UpgradeModule.Purchase(player, upgradeName, cash)
				if ok then
					notify(player, upgradeName .. " upgraded to level " .. result .. "!")
				else
					notify(player, "Cannot upgrade " .. upgradeName .. ": " .. result)
				end
			end)
		end
	end
end

-- ── Safe zone: cancel WantedLevel while inside ────────────────────────────────
-- We poll every few seconds; a cleaner v2 approach would use .Touched events.
task.spawn(function()
	while true do
		task.wait(2)
		local hideoutsFolder = Workspace:FindFirstChild("Hideouts")
		if not hideoutsFolder then continue end

		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			if not character then continue end
			local hrp = character:FindFirstChild("HumanoidRootPart")
			if not hrp then continue end

			for _, zone in ipairs(hideoutsFolder:GetDescendants()) do
				if zone:IsA("BasePart") and zone.Name == "HideoutZone" then
					local rel  = zone.CFrame:PointToObjectSpace(hrp.Position)
					local half = zone.Size * 0.5
					local inside = math.abs(rel.X) <= half.X
						and math.abs(rel.Y) <= half.Y + 5
						and math.abs(rel.Z) <= half.Z

					if inside then
						local ls = player:FindFirstChild("leaderstats")
						local wl = ls and ls:FindFirstChild("WantedLevel")
						if wl and wl.Value > 0 then
							wl.Value = 0
						end
					end
				end
			end
		end
	end
end)

-- ── Boot hideout(s) ───────────────────────────────────────────────────────────
local hideoutsFolder = Workspace:WaitForChild("Hideouts", 10)
if hideoutsFolder then
	local function trySetupHideout(child)
		local station = child:FindFirstChild("UpgradeStation", true)
			or (child.Name == "UpgradeStation" and child)
		if station then
			setupUpgradeStation(station)
		end
	end

	for _, child in ipairs(hideoutsFolder:GetChildren()) do
		trySetupHideout(child)
	end
	hideoutsFolder.ChildAdded:Connect(trySetupHideout)
else
	warn("HideoutScript: Workspace.Hideouts folder not found.")
end

-- ── Remote handler for client-triggered upgrades ──────────────────────────────
Remotes.UpgradeHideout.OnServerEvent:Connect(function(player, upgradeName)
	-- Validate the upgrade name to prevent spoofing.
	local valid = false
	for _, name in ipairs(UPGRADE_NAMES) do
		if name == upgradeName then valid = true break end
	end
	if not valid then return end

	local cash, _ = getStats(player)
	if not cash then return end

	local ok, result = UpgradeModule.Purchase(player, upgradeName, cash)
	if ok then
		notify(player, upgradeName .. " upgraded to level " .. result .. "!")
	end
end)
