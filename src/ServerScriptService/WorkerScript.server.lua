-- WorkerScript
-- Place as Script inside ServerScriptService
-- The worker board (hiring) plus the behaviour loops for every worker type:
--   Courier    — auto-sells one vault item on a timer
--   Scout      — warns you when a patrol gets close
--   Producer   — crafts goods into the vault (needs the Crafting Table)
--   Guard / Hacker / Negotiator — passive; checked by Police/BuySell scripts

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace         = game:GetService("Workspace")

local Remotes = ReplicatedStorage:WaitForChild("Remotes", 30)
	or error("WorkerScript: Remotes folder not found.")

local Modules = ReplicatedStorage:WaitForChild("Modules", 30)
	or error("WorkerScript: Modules folder not found.")
local GameConfig      = require(Modules:WaitForChild("GameConfig"))
local InventoryModule = require(Modules:WaitForChild("InventoryModule"))
local PriceModule     = require(Modules:WaitForChild("PriceModule"))
local UpgradeModule   = require(Modules:WaitForChild("UpgradeModule"))
local WorkerModule    = require(Modules:WaitForChild("WorkerModule"))

local function getStats(player)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then return nil end
	return ls:FindFirstChild("Cash"), ls:FindFirstChild("Reputation")
end

local function notify(player, message)
	Remotes.Notify:FireClient(player, message)
end

-- ── Worker board (hiring) ─────────────────────────────────────────────────────
local function setupWorkerBoard(board)
	for _, workerType in ipairs(GameConfig.WorkerOrder) do
		local def = GameConfig.Workers[workerType]
		local promptName = "HirePrompt_" .. workerType
		if not board:FindFirstChild(promptName, true) then
			local part = board:IsA("Model")
				and (board.PrimaryPart or board:FindFirstChildWhichIsA("BasePart"))
				or board
			if part then
				local prompt = Instance.new("ProximityPrompt")
				prompt.Name = promptName
				prompt.ActionText = ("Hire %s ($%d)"):format(def.displayName, def.cost)
				prompt.ObjectText = "Worker Board"
				prompt.HoldDuration = 0.8
				prompt.MaxActivationDistance = 8
				prompt.Parent = part

				prompt.Triggered:Connect(function(player)
					local cash, rep = getStats(player)
					if not cash or not rep then return end
					local ok, reason = WorkerModule.Hire(player, workerType, cash, rep)
					if ok then
						notify(player, def.displayName .. " hired! " .. def.desc)
					else
						notify(player, "Can't hire " .. def.displayName .. ": " .. reason)
					end
				end)
			end
		end
	end
end

local hideoutsFolder = Workspace:WaitForChild("Hideouts", 30)
if hideoutsFolder then
	local function trySetup(child)
		local board = child:FindFirstChild("WorkerBoard", true)
			or (child.Name == "WorkerBoard" and child)
		if board then setupWorkerBoard(board) end
	end
	for _, child in ipairs(hideoutsFolder:GetChildren()) do
		trySetup(child)
	end
	hideoutsFolder.ChildAdded:Connect(trySetup)
end

-- ── Courier: auto-sells the best vault item on a timer ───────────────────────
task.spawn(function()
	while true do
		task.wait(GameConfig.COURIER_INTERVAL)
		for _, player in ipairs(Players:GetPlayers()) do
			if WorkerModule.Has(player, "Courier") then
				local item = InventoryModule.GetBestVaultItem(player)
				if item then
					InventoryModule.RemoveVaultItem(player, item, 1)
					PriceModule.RecordSale(item, 1)
					-- The courier takes a 10% cut for the legwork.
					local price = math.floor(PriceModule.GetSellPrice(item) * 0.9)
					local cash = getStats(player)
					if cash then
						cash.Value = cash.Value + price
						notify(player, ("Courier moved 1x %s: +$%d")
							:format(GameConfig.Items[item].displayName, price))
					end
				end
			end
		end
	end
end)

-- ── Producer: crafts goods into the vault ─────────────────────────────────────
task.spawn(function()
	while true do
		task.wait(GameConfig.PRODUCER_INTERVAL)
		for _, player in ipairs(Players:GetPlayers()) do
			if WorkerModule.Has(player, "Producer") and UpgradeModule.HasCraftingTable(player) then
				local space = UpgradeModule.GetVaultCapacity(player) - InventoryModule.GetVaultCount(player)
				if space > 0 then
					InventoryModule.AddVaultItem(player, GameConfig.PRODUCER_ITEM, 1)
					notify(player, ("Producer crafted 1x %s into your vault.")
						:format(GameConfig.Items[GameConfig.PRODUCER_ITEM].displayName))
				end
			end
		end
	end
end)

-- ── Scout: warns when a patrol closes in while you're carrying ────────────────
local SCOUT_RANGE = 50
local SCOUT_COOLDOWN = 15
local lastScoutWarning = {} -- [player] = os.clock()

Players.PlayerRemoving:Connect(function(player)
	lastScoutWarning[player] = nil
end)

task.spawn(function()
	while true do
		task.wait(4)
		local npcFolder = Workspace:FindFirstChild("NPCs")
		if not npcFolder then continue end

		for _, player in ipairs(Players:GetPlayers()) do
			if WorkerModule.Has(player, "Scout")
				and InventoryModule.HasIllegalItems(player)
				and os.clock() - (lastScoutWarning[player] or 0) > SCOUT_COOLDOWN then
				local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if hrp then
					for _, npc in ipairs(npcFolder:GetChildren()) do
						if npc:IsA("Model") and npc.Name:sub(1, 6) == "Police" then
							local copHRP = npc:FindFirstChild("HumanoidRootPart")
							if copHRP and (copHRP.Position - hrp.Position).Magnitude <= SCOUT_RANGE then
								lastScoutWarning[player] = os.clock()
								notify(player, "SCOUT: patrol closing in on your position — move!")
								break
							end
						end
					end
				end
			end
		end
	end
end)
