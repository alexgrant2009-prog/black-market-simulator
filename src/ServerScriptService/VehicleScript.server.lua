-- VehicleScript
-- Place as Script inside ServerScriptService
-- The garage pad: buy vehicles, then deploy/store them. A deployed vehicle
-- changes your speed and carry capacity (and how suspicious you look) and
-- shows as a board/chassis under your character.

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace         = game:GetService("Workspace")

local Remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
	or error("VehicleScript: Remotes folder not found.")

local Modules = ReplicatedStorage:WaitForChild("Modules", 30)
	or error("VehicleScript: Modules folder not found.")
local GameConfig    = require(Modules:WaitForChild("GameConfig"))
local VehicleModule = require(Modules:WaitForChild("VehicleModule"))

local VEHICLE_COLORS = {
	Bicycle      = Color3.fromRGB(200, 60, 60),
	Motorcycle   = Color3.fromRGB(30, 30, 30),
	Van          = Color3.fromRGB(220, 220, 220),
	Boat         = Color3.fromRGB(60, 120, 200),
	ArmoredTruck = Color3.fromRGB(70, 80, 70),
	Helicopter   = Color3.fromRGB(40, 40, 60),
}

local function getStats(player)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then return nil end
	return ls:FindFirstChild("Cash"), ls:FindFirstChild("Reputation")
end

local function notify(player, message)
	Remotes.Notify:FireClient(player, message)
end

-- ── Apply / remove the deployed vehicle on the character ──────────────────────
local function clearVehicleVisual(character)
	local existing = character:FindFirstChild("DeployedVehicle")
	if existing then existing:Destroy() end
end

local function applyVehicle(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not hrp then return end

	clearVehicleVisual(character)
	humanoid.WalkSpeed = VehicleModule.GetSpeed(player)

	local active = VehicleModule.GetActive(player)
	if not active then return end

	-- A simple ride visual under the character's feet.
	local board = Instance.new("Part")
	board.Name = "DeployedVehicle"
	board.Size = Vector3.new(3, 0.4, 5)
	board.Color = VEHICLE_COLORS[active] or Color3.fromRGB(100, 100, 100)
	board.Material = Enum.Material.Metal
	board.CanCollide = false
	board.Massless = true
	board.CFrame = hrp.CFrame * CFrame.new(0, -2.8, 0)

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hrp
	weld.Part1 = board
	weld.Parent = board
	board.Parent = character
end

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function()
		task.wait(0.5)
		applyVehicle(player)
	end)
end)

-- ── Garage pad prompts ────────────────────────────────────────────────────────
local function setupGaragePad(pad)
	for _, vehicleName in ipairs(GameConfig.VehicleOrder) do
		local def = GameConfig.Vehicles[vehicleName]
		local promptName = "VehiclePrompt_" .. vehicleName
		if not pad:FindFirstChild(promptName, true) then
			local part = pad:IsA("Model")
				and (pad.PrimaryPart or pad:FindFirstChildWhichIsA("BasePart"))
				or pad
			if part then
				local prompt = Instance.new("ProximityPrompt")
				prompt.Name = promptName
				prompt.ActionText = ("%s ($%d) — buy/deploy/store"):format(def.displayName, def.cost)
				prompt.ObjectText = "Garage"
				prompt.HoldDuration = 0.8
				prompt.MaxActivationDistance = 10
				prompt.Parent = part

				prompt.Triggered:Connect(function(player)
					local cash, rep = getStats(player)
					if not cash or not rep then return end

					if not VehicleModule.Owns(player, vehicleName) then
						local ok, reason = VehicleModule.Buy(player, vehicleName, cash, rep)
						if ok then
							notify(player, ("Bought the %s! Interact again to deploy it."):format(def.displayName))
						else
							notify(player, "Can't buy " .. def.displayName .. ": " .. reason)
						end
						return
					end

					if VehicleModule.GetActive(player) == vehicleName then
						VehicleModule.SetActive(player, nil)
						notify(player, def.displayName .. " stored. You're on foot.")
					else
						VehicleModule.SetActive(player, vehicleName)
						notify(player, ("%s deployed! Speed %d, +%d carry slots.")
							:format(def.displayName, def.speed, def.carryBonus))
					end
					applyVehicle(player)
				end)
			end
		end
	end
end

local hideoutsFolder = Workspace:WaitForChild("Hideouts", 30)
if hideoutsFolder then
	local function trySetup(child)
		local pad = child:FindFirstChild("GaragePad", true)
			or (child.Name == "GaragePad" and child)
		if pad then setupGaragePad(pad) end
	end
	for _, child in ipairs(hideoutsFolder:GetChildren()) do
		trySetup(child)
	end
	hideoutsFolder.ChildAdded:Connect(trySetup)
end
