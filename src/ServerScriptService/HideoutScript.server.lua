-- HideoutScript
-- Place as Script inside ServerScriptService
-- Hideout systems: the upgrade station (all 8 upgrades), the vault
-- (deposit/withdraw), the secret tunnel escape, and visual decorations
-- that appear in the hideout as upgrades are purchased.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace         = game:GetService("Workspace")

local Remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
	or error("HideoutScript: Remotes folder not found.")

local Modules = ReplicatedStorage:WaitForChild("Modules", 30)
	or error("HideoutScript: Modules folder not found.")
local GameConfig      = require(Modules:WaitForChild("GameConfig"))
local InventoryModule = require(Modules:WaitForChild("InventoryModule"))
local UpgradeModule   = require(Modules:WaitForChild("UpgradeModule"))
local VehicleModule   = require(Modules:WaitForChild("VehicleModule"))
local GearModule      = require(Modules:WaitForChild("GearModule"))

-- ── Helpers ───────────────────────────────────────────────────────────────────
local function getStats(player)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then return nil end
	return ls:FindFirstChild("Cash"), ls:FindFirstChild("Reputation")
end

local function notify(player, message)
	Remotes.Notify:FireClient(player, message)
end

local function promptOn(target, name, actionText, objectText, holdDuration)
	local existing = target:FindFirstChild(name, true)
	if existing then return existing end
	local part = target:IsA("Model")
		and (target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart"))
		or target
	if not part then return nil end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = holdDuration or 0.8
	prompt.MaxActivationDistance = 8
	prompt.Parent = part
	return prompt
end

-- ── Visual decorations as the hideout levels up ───────────────────────────────
-- Simple parts spawned around the hideout zone the first time each upgrade
-- tier is purchased, so the base visibly grows with your empire.
local DECO_OFFSETS = {
	Storage         = { offset = Vector3.new(-8, 1.5, -8), size = Vector3.new(3, 3, 3),   color = Color3.fromRGB(120, 85, 50)  }, -- crates
	Cameras         = { offset = Vector3.new(0, 7, -9),    size = Vector3.new(1, 1, 2),   color = Color3.fromRGB(20, 20, 20)   },
	SecretTunnel    = { offset = Vector3.new(8, 0.5, -8),  size = Vector3.new(4, 1, 4),   color = Color3.fromRGB(40, 40, 40)   }, -- hatch
	WorkerRoom      = { offset = Vector3.new(-8, 2, 8),    size = Vector3.new(4, 4, 4),   color = Color3.fromRGB(90, 90, 110)  },
	CraftingTable   = { offset = Vector3.new(0, 1.5, 8),   size = Vector3.new(4, 3, 2),   color = Color3.fromRGB(140, 100, 40) },
	Garage          = { offset = Vector3.new(12, 2, 0),    size = Vector3.new(6, 4, 6),   color = Color3.fromRGB(70, 70, 70)   },
	Vault           = { offset = Vector3.new(8, 2, 8),     size = Vector3.new(4, 4, 3),   color = Color3.fromRGB(60, 60, 70)   },
	DisguiseStation = { offset = Vector3.new(-12, 2, 0),   size = Vector3.new(2, 4, 4),   color = Color3.fromRGB(150, 60, 60)  },
}

local function findHideoutOrigin()
	local hideoutsFolder = Workspace:FindFirstChild("Hideouts")
	if not hideoutsFolder then return nil end
	for _, zone in ipairs(hideoutsFolder:GetDescendants()) do
		if zone:IsA("BasePart") and zone.Name == "HideoutZone" then
			return zone, hideoutsFolder
		end
	end
	return nil
end

local function addDecoration(upgradeName, level)
	local cfg = DECO_OFFSETS[upgradeName]
	local zone, parent = findHideoutOrigin()
	if not cfg or not zone then return end

	local name = "Deco_" .. upgradeName .. "_" .. level
	if parent:FindFirstChild(name, true) then return end

	local deco = Instance.new("Part")
	deco.Name = name
	deco.Anchored = true
	deco.Size = cfg.size
	deco.Color = cfg.color
	deco.Material = Enum.Material.Metal
	-- Higher levels stack upward so growth is obvious at a glance.
	deco.CFrame = zone.CFrame
		* CFrame.new(cfg.offset + Vector3.new(0, (level - 1) * cfg.size.Y, 0))
	deco.Parent = parent
end

-- ── Upgrade station ───────────────────────────────────────────────────────────
local function setupUpgradeStation(station)
	for _, upgradeName in ipairs(GameConfig.UpgradeOrder) do
		local def = GameConfig.Upgrades[upgradeName]
		local prompt = promptOn(station, "UpgradePrompt_" .. upgradeName,
			"Upgrade " .. def.displayName, "Hideout Station")

		if prompt then
			prompt.Triggered:Connect(function(player)
				local cash = getStats(player)
				if not cash then return end

				local cost = UpgradeModule.GetUpgradeCost(player, upgradeName)
				if not cost then
					notify(player, def.displayName .. " is already at max level!")
					return
				end

				local ok, result = UpgradeModule.Purchase(player, upgradeName, cash)
				if ok then
					notify(player, ("%s upgraded to level %d! %s"):format(def.displayName, result, def.desc))
					addDecoration(upgradeName, result)
				else
					notify(player, "Cannot upgrade " .. def.displayName .. ": " .. result)
				end
			end)
		end
	end
end

-- ── Vault station ─────────────────────────────────────────────────────────────
local function setupVaultStation(station)
	local depositPrompt = promptOn(station, "VaultPrompt_Deposit", "Deposit all goods", "Vault")
	local withdrawPrompt = promptOn(station, "VaultPrompt_Withdraw", "Withdraw all goods", "Vault")

	if depositPrompt then
		depositPrompt.Triggered:Connect(function(player)
			local capacity = UpgradeModule.GetVaultCapacity(player)
			if capacity <= 0 then
				notify(player, "You need the Vault upgrade first!")
				return
			end
			local space = capacity - InventoryModule.GetVaultCount(player)
			local moved = InventoryModule.DepositAll(player, space)
			if moved > 0 then
				notify(player, ("Stashed %d items in the vault — safe from busts."):format(moved))
			else
				notify(player, space <= 0 and "Vault is full!" or "Nothing to deposit.")
			end
		end)
	end

	if withdrawPrompt then
		withdrawPrompt.Triggered:Connect(function(player)
			local carryCap = UpgradeModule.GetMaxStorage(player)
				+ VehicleModule.GetCarryBonus(player)
				+ GearModule.GetCarryBonus(player)
			local space = carryCap - InventoryModule.GetCarriedCount(player)
			local moved = InventoryModule.WithdrawAll(player, space)
			if moved > 0 then
				notify(player, ("Took %d items out of the vault. Move 'em."):format(moved))
			else
				notify(player, space <= 0 and "You can't carry any more!" or "Vault is empty.")
			end
		end)
	end
end

-- ── Secret tunnel ─────────────────────────────────────────────────────────────
local function setupTunnel(entrance)
	local prompt = promptOn(entrance, "TunnelPrompt", "Use secret tunnel", "???", 1.0)
	if not prompt then return end

	prompt.Triggered:Connect(function(player)
		if not UpgradeModule.HasSecretTunnel(player) then
			notify(player, "There's a loose panel here... buy the Secret Tunnel upgrade to use it.")
			return
		end
		local exit = Workspace:FindFirstChild("TunnelExit", true)
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		if exit and hrp then
			hrp.CFrame = exit.CFrame + Vector3.new(0, 3, 0)
			notify(player, "You slip through the tunnel and surface at the Docks.")
		end
	end)
end

-- ── Boot hideout(s) ───────────────────────────────────────────────────────────
local hideoutsFolder = Workspace:WaitForChild("Hideouts", 30)
if hideoutsFolder then
	local function trySetup(child)
		local station = child:FindFirstChild("UpgradeStation", true)
			or (child.Name == "UpgradeStation" and child)
		if station then setupUpgradeStation(station) end

		local vault = child:FindFirstChild("VaultStation", true)
			or (child.Name == "VaultStation" and child)
		if vault then setupVaultStation(vault) end

		local tunnel = child:FindFirstChild("TunnelEntrance", true)
			or (child.Name == "TunnelEntrance" and child)
		if tunnel then setupTunnel(tunnel) end
	end

	for _, child in ipairs(hideoutsFolder:GetChildren()) do
		trySetup(child)
	end
	hideoutsFolder.ChildAdded:Connect(trySetup)
else
	warn("HideoutScript: Workspace.Hideouts folder not found.")
end
