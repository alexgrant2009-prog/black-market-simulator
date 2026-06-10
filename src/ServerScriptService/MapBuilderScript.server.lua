-- MapBuilderScript
-- Place as Script inside ServerScriptService
-- Procedurally builds the whole city on server start if no map exists yet:
-- districts, roads, buildings, the hideout, dealers, the police station with
-- jail, NPC rigs, waypoints, checkpoints, and warehouse crates.
--
-- To use your own hand-built map instead, either add a model named "BMS_Map"
-- to Workspace or set the Workspace attribute BMS_SkipMapBuilder = true,
-- then create the standard folders (NPCs, Dealers, Districts, Hideouts,
-- PoliceWaypoints, Checkpoints, Crates) yourself.

local Workspace = game:GetService("Workspace")

if Workspace:GetAttribute("BMS_SkipMapBuilder") then return end
if Workspace:FindFirstChild("BMS_Map") then return end

-- ── Builders ──────────────────────────────────────────────────────────────────
local map = Instance.new("Model")
map.Name = "BMS_Map"

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in pairs(props) do
		p[key] = value
	end
	if not props.Parent then
		p.Parent = map
	end
	return p
end

local function label(target, text, color)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.new(0, 180, 0, 36)
	billboard.StudsOffset = Vector3.new(0, target.Size.Y / 2 + 3, 0)
	billboard.MaxDistance = 200
	billboard.Parent = target

	local textLabel = Instance.new("TextLabel")
	textLabel.Size = UDim2.new(1, 0, 1, 0)
	textLabel.BackgroundTransparency = 1
	textLabel.Text = text
	textLabel.TextColor3 = color or Color3.new(1, 1, 1)
	textLabel.TextStrokeTransparency = 0.2
	textLabel.TextScaled = true
	textLabel.Font = Enum.Font.GothamBold
	textLabel.Parent = billboard
end

-- Static dealer statue with the attributes BuySellScript looks for.
local function makeDealer(parent, name, x, z, color, attributes, labelText)
	local model = Instance.new("Model")
	model.Name = name
	for key, value in pairs(attributes) do
		model:SetAttribute(key, value)
	end

	local body = part({
		Name = "Body", Size = Vector3.new(2, 5, 2), Color = color,
		Material = Enum.Material.SmoothPlastic,
		CFrame = CFrame.new(x, 3, z), Parent = model,
	})
	part({
		Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6),
		Color = Color3.fromRGB(255, 204, 153),
		CFrame = CFrame.new(x, 6.3, z), Parent = model,
	})
	model.PrimaryPart = body
	label(body, labelText, color)
	model.Parent = parent
	return model
end

-- Walking NPC rig (Humanoid + welded body parts) for police and civilians.
local function makeRig(parent, name, x, z, bodyColor)
	local model = Instance.new("Model")
	model.Name = name

	local hrp = part({
		Name = "HumanoidRootPart", Size = Vector3.new(2, 2, 1),
		Transparency = 1, CanCollide = true, Anchored = false,
		CFrame = CFrame.new(x, 3.5, z), Parent = model,
	})
	local torso = part({
		Name = "Torso", Size = Vector3.new(2, 2, 1), Color = bodyColor,
		CanCollide = false, Anchored = false,
		CFrame = hrp.CFrame, Parent = model,
	})
	local legs = part({
		Name = "Legs", Size = Vector3.new(2, 2, 1), Color = Color3.fromRGB(40, 40, 45),
		CanCollide = false, Anchored = false,
		CFrame = hrp.CFrame * CFrame.new(0, -2, 0), Parent = model,
	})
	local head = part({
		Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4),
		Color = Color3.fromRGB(255, 204, 153),
		CanCollide = false, Anchored = false,
		CFrame = hrp.CFrame * CFrame.new(0, 1.7, 0), Parent = model,
	})
	for _, bodyPart in ipairs({ torso, legs, head }) do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hrp
		weld.Part1 = bodyPart
		weld.Parent = hrp
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.HipHeight = 2
	humanoid.MaxHealth = 100
	humanoid.Health = 100
	humanoid.Parent = model

	model.PrimaryPart = hrp
	if name:sub(1, 6) == "Police" then
		label(hrp, "POLICE", Color3.fromRGB(80, 140, 255))
	end
	model.Parent = parent
	return model
end

-- ── Ground & water ────────────────────────────────────────────────────────────
part({
	Name = "Ground", Size = Vector3.new(1000, 1, 1000),
	Color = Color3.fromRGB(58, 65, 58), Material = Enum.Material.Concrete,
	CFrame = CFrame.new(0, 0, 0),
})
part({ -- harbor water past the Docks
	Name = "Water", Size = Vector3.new(520, 1, 120),
	Color = Color3.fromRGB(40, 90, 140), Material = Enum.Material.Glass,
	CFrame = CFrame.new(-240, -0.2, 400),
})

-- ── Roads ─────────────────────────────────────────────────────────────────────
local ROAD_COLOR = Color3.fromRGB(35, 35, 38)
for _, x in ipairs({ -120, 0, 120 }) do
	part({
		Name = "RoadNS", Size = Vector3.new(20, 0.2, 1000), Color = ROAD_COLOR,
		Material = Enum.Material.Asphalt, CFrame = CFrame.new(x, 0.6, 0),
	})
end
for _, z in ipairs({ -120, 0, 120 }) do
	part({
		Name = "RoadEW", Size = Vector3.new(1000, 0.2, 20), Color = ROAD_COLOR,
		Material = Enum.Material.Asphalt, CFrame = CFrame.new(0, 0.6, z),
	})
end

-- ── Districts ─────────────────────────────────────────────────────────────────
-- key, center x/z, tile size, ground color, building heights {min, max}
local DISTRICTS = {
	{ key = "Slums",        x = -240, z = -240, size = 200, color = Color3.fromRGB(85, 75, 60),   heights = { 10, 16 } },
	{ key = "Docks",        x = -240, z = 240,  size = 200, color = Color3.fromRGB(70, 80, 90),   heights = { 12, 18 } },
	{ key = "Warehouse",    x = 240,  z = 240,  size = 200, color = Color3.fromRGB(95, 85, 70),   heights = { 18, 26 } },
	{ key = "Downtown",     x = 0,    z = 0,    size = 200, color = Color3.fromRGB(75, 75, 85),   heights = { 35, 60 } },
	{ key = "RichDistrict", x = 240,  z = -240, size = 200, color = Color3.fromRGB(110, 105, 80), heights = { 45, 70 } },
}

local DISTRICT_NAMES = {
	Slums = "THE SLUMS", Docks = "THE DOCKS", Warehouse = "WAREHOUSE ROW",
	Downtown = "DOWNTOWN", RichDistrict = "GOLD HEIGHTS",
}

local districtsFolder = Instance.new("Folder")
districtsFolder.Name = "Districts"

local BUILDING_SPOTS = { { -60, 50 }, { 55, -55 }, { -55, -60 }, { 60, 60 } }

for index, d in ipairs(DISTRICTS) do
	-- Colored ground tile
	part({
		Name = "Tile_" .. d.key, Size = Vector3.new(d.size, 0.4, d.size),
		Color = d.color, Material = Enum.Material.Concrete,
		CFrame = CFrame.new(d.x, 0.5, d.z),
	})
	-- Invisible zone volume with the District attribute (used by WorldUtil)
	local zone = part({
		Name = "Zone_" .. d.key, Size = Vector3.new(d.size, 80, d.size),
		Transparency = 1, CanCollide = false,
		CFrame = CFrame.new(d.x, 40, d.z), Parent = districtsFolder,
	})
	zone:SetAttribute("District", d.key)
	-- Sign post at the district center
	local post = part({
		Name = "Sign_" .. d.key, Size = Vector3.new(1, 14, 1),
		Color = Color3.fromRGB(120, 120, 120), Material = Enum.Material.Metal,
		CFrame = CFrame.new(d.x, 7.5, d.z),
	})
	label(post, DISTRICT_NAMES[d.key], d.color:Lerp(Color3.new(1, 1, 1), 0.5))

	-- Buildings (skip the center spot so dealers and signs stay clear)
	for spotIndex, spot in ipairs(BUILDING_SPOTS) do
		local height = d.heights[1] + ((index * 7 + spotIndex * 13) % (d.heights[2] - d.heights[1]))
		local building = part({
			Name = "Building_" .. d.key .. spotIndex,
			Size = Vector3.new(38, height, 38),
			Color = d.color:Lerp(Color3.new(0, 0, 0), 0.3),
			Material = Enum.Material.Brick,
			CFrame = CFrame.new(d.x + spot[1], height / 2 + 0.7, d.z + spot[2]),
		})
		-- Rooftop access on the first building of each district
		if spotIndex == 1 then
			local truss = Instance.new("TrussPart")
			truss.Anchored = true
			truss.Size = Vector3.new(2, height, 2)
			truss.CFrame = building.CFrame * CFrame.new(20, 0, 0)
			truss.Parent = map
		end
	end
end

districtsFolder.Parent = Workspace

-- ── Spawn ─────────────────────────────────────────────────────────────────────
local spawnLocation = Instance.new("SpawnLocation")
spawnLocation.Size = Vector3.new(12, 1, 12)
spawnLocation.Anchored = true
spawnLocation.Neutral = true
spawnLocation.Color = Color3.fromRGB(60, 60, 60)
spawnLocation.CFrame = CFrame.new(-160, 1, -160)
spawnLocation.Parent = map

-- ── Hideout (in the Slums) ────────────────────────────────────────────────────
local hideoutsFolder = Instance.new("Folder")
hideoutsFolder.Name = "Hideouts"

local hideout = Instance.new("Model")
hideout.Name = "MainHideout"
local H = CFrame.new(-280, 0, -280)

part({ -- floor
	Name = "Floor", Size = Vector3.new(36, 1, 36), Color = Color3.fromRGB(45, 42, 40),
	Material = Enum.Material.WoodPlanks, CFrame = H * CFrame.new(0, 1, 0), Parent = hideout,
})
for _, wall in ipairs({
	{ Vector3.new(36, 12, 1), CFrame.new(0, 7, -18) },   -- back
	{ Vector3.new(1, 12, 36), CFrame.new(-18, 7, 0) },   -- left
	{ Vector3.new(1, 12, 36), CFrame.new(18, 7, 0) },    -- right
	{ Vector3.new(12, 12, 1), CFrame.new(-12, 7, 18) },  -- front-left (door gap in middle)
	{ Vector3.new(12, 12, 1), CFrame.new(12, 7, 18) },   -- front-right
}) do
	part({
		Name = "Wall", Size = wall[1], Color = Color3.fromRGB(60, 55, 50),
		Material = Enum.Material.Brick, CFrame = H * wall[2], Parent = hideout,
	})
end

local hideoutZone = part({ -- safe zone volume
	Name = "HideoutZone", Size = Vector3.new(36, 16, 36),
	Transparency = 0.95, CanCollide = false, Color = Color3.fromRGB(0, 170, 80),
	CFrame = H * CFrame.new(0, 9, 0), Parent = hideout,
})
label(hideoutZone, "HIDEOUT (SAFE)", Color3.fromRGB(0, 220, 110))

local function hideoutStation(name, offset, color, text)
	local station = part({
		Name = name, Size = Vector3.new(4, 4, 2), Color = color,
		Material = Enum.Material.Metal, CFrame = H * CFrame.new(offset), Parent = hideout,
	})
	label(station, text, color:Lerp(Color3.new(1, 1, 1), 0.5))
	return station
end

hideoutStation("UpgradeStation", Vector3.new(-14, 3.5, 14),  Color3.fromRGB(200, 160, 40), "UPGRADES")
hideoutStation("VaultStation",   Vector3.new(-14, 3.5, -14), Color3.fromRGB(120, 120, 140), "VAULT")
hideoutStation("WorkerBoard",    Vector3.new(14, 3.5, 14),   Color3.fromRGB(80, 140, 200), "WORKERS")
hideoutStation("MissionBoard",   Vector3.new(14, 3.5, -14),  Color3.fromRGB(180, 60, 60), "MISSIONS")

part({ -- secret tunnel hatch
	Name = "TunnelEntrance", Size = Vector3.new(4, 0.5, 4), Color = Color3.fromRGB(30, 30, 30),
	Material = Enum.Material.DiamondPlate, CFrame = H * CFrame.new(0, 1.6, -15), Parent = hideout,
})
local garagePad = part({
	Name = "GaragePad", Size = Vector3.new(10, 0.5, 10), Color = Color3.fromRGB(90, 90, 95),
	Material = Enum.Material.DiamondPlate, CFrame = H * CFrame.new(0, 1.6, 26), Parent = hideout,
})
label(garagePad, "GARAGE", Color3.fromRGB(180, 180, 190))

hideout.Parent = hideoutsFolder
hideoutsFolder.Parent = Workspace

-- Secret tunnel surfaces at the Docks.
part({
	Name = "TunnelExit", Size = Vector3.new(4, 0.5, 4), Color = Color3.fromRGB(30, 30, 30),
	Material = Enum.Material.DiamondPlate, CFrame = CFrame.new(-240, 0.9, 180),
})

-- ── Police station & jail (east side) ─────────────────────────────────────────
local station = part({
	Name = "PoliceStation", Size = Vector3.new(40, 22, 40),
	Color = Color3.fromRGB(50, 70, 120), Material = Enum.Material.Concrete,
	CFrame = CFrame.new(390, 11.7, 0),
})
label(station, "POLICE STATION", Color3.fromRGB(120, 170, 255))

local JAIL = CFrame.new(340, 0, 0)
part({
	Name = "JailFloor", Size = Vector3.new(14, 1, 14), Color = Color3.fromRGB(70, 70, 75),
	CFrame = JAIL * CFrame.new(0, 1, 0),
})
for _, wall in ipairs({
	{ Vector3.new(14, 12, 1), CFrame.new(0, 7, -7) },
	{ Vector3.new(14, 12, 1), CFrame.new(0, 7, 7) },
	{ Vector3.new(1, 12, 14), CFrame.new(-7, 7, 0) },
	{ Vector3.new(1, 12, 14), CFrame.new(7, 7, 0) },
	{ Vector3.new(14, 1, 14), CFrame.new(0, 13, 0) },
}) do
	part({
		Name = "JailWall", Size = wall[1], Color = Color3.fromRGB(90, 90, 95),
		Material = Enum.Material.Metal, Transparency = 0.3, CFrame = JAIL * wall[2],
	})
end
part({
	Name = "JailSpawn", Size = Vector3.new(2, 1, 2), Transparency = 1, CanCollide = false,
	CFrame = JAIL * CFrame.new(0, 2, 0),
})

-- ── Dealers ───────────────────────────────────────────────────────────────────
local dealersFolder = Instance.new("Folder")
dealersFolder.Name = "Dealers"

makeDealer(dealersFolder, "BuyDealer_Slums", -180, -240, Color3.fromRGB(90, 60, 40),
	{ DealerType = "Buy", Items = "FakeID,CounterfeitGoods" }, "DEALER (starter goods)")
makeDealer(dealersFolder, "BuyDealer_Docks", -180, 240, Color3.fromRGB(60, 70, 90),
	{ DealerType = "Buy", Items = "StolenTech,RareMedicine" }, "DEALER (hot goods)")
makeDealer(dealersFolder, "BuyDealer_Warehouse", 180, 240, Color3.fromRGB(80, 60, 90),
	{ DealerType = "Buy", Items = "EncryptedDrives,LuxuryWatches" }, "DEALER (elite goods)")

makeDealer(dealersFolder, "Fence_Slums", -240, -180, Color3.fromRGB(120, 90, 60),
	{ DealerType = "Sell", District = "Slums" }, "FENCE (90% rate)")
makeDealer(dealersFolder, "Fence_Docks", -300, 240, Color3.fromRGB(100, 110, 130),
	{ DealerType = "Sell", District = "Docks" }, "FENCE (100% rate)")
makeDealer(dealersFolder, "Fence_Warehouse", 240, 180, Color3.fromRGB(130, 110, 80),
	{ DealerType = "Sell", District = "Warehouse" }, "FENCE (105% / 25 rep)")
makeDealer(dealersFolder, "Fence_Downtown", 40, 40, Color3.fromRGB(110, 110, 130),
	{ DealerType = "Sell", District = "Downtown" }, "FENCE (115% / 75 rep)")
makeDealer(dealersFolder, "Fence_Rich", 240, -240, Color3.fromRGB(180, 160, 70),
	{ DealerType = "Sell", District = "RichDistrict" }, "BUYER (135% / 150 rep)")

makeDealer(dealersFolder, "GearDealer_Docks", -240, 300, Color3.fromRGB(50, 90, 70),
	{ DealerType = "Gear" }, "GEAR SHOP")

dealersFolder.Parent = Workspace

-- ── Warehouse crates ──────────────────────────────────────────────────────────
local cratesFolder = Instance.new("Folder")
cratesFolder.Name = "Crates"
for i, pos in ipairs({ { 280, 280 }, { 300, 244 }, { 264, 304 }, { 296, 300 } }) do
	part({
		Name = "Crate" .. i, Size = Vector3.new(5, 5, 5),
		Color = Color3.fromRGB(130, 95, 55), Material = Enum.Material.Wood,
		CFrame = CFrame.new(pos[1], 3.2, pos[2]), Parent = cratesFolder,
	})
end
cratesFolder.Parent = Workspace

-- ── Police waypoints, checkpoints, NPCs ───────────────────────────────────────
local waypointsFolder = Instance.new("Folder")
waypointsFolder.Name = "PoliceWaypoints"
local WAYPOINTS = {
	{ 0, 0 }, { 0, 120 }, { 120, 120 }, { 120, 0 }, { 120, -120 }, { 0, -120 },
	{ -120, -120 }, { -120, 0 }, { -120, 120 }, { 0, 240 }, { 240, 0 }, { 0, -240 }, { -240, 0 },
}
for i, pos in ipairs(WAYPOINTS) do
	part({
		Name = string.format("Waypoint%02d", i), Size = Vector3.new(2, 1, 2),
		Transparency = 1, CanCollide = false,
		CFrame = CFrame.new(pos[1], 1, pos[2]), Parent = waypointsFolder,
	})
end
waypointsFolder.Parent = Workspace

local checkpointsFolder = Instance.new("Folder")
checkpointsFolder.Name = "Checkpoints"
for i, pos in ipairs({ { 0, 120 }, { 120, 0 }, { -120, 0 } }) do
	for side = -1, 1, 2 do -- gate pillars on the road edges
		part({
			Name = "GatePillar", Size = Vector3.new(2, 10, 2),
			Color = Color3.fromRGB(200, 200, 210), Material = Enum.Material.Metal,
			CFrame = CFrame.new(pos[1] + side * 11, 5.5, pos[2]),
		})
	end
	local gateBar = part({
		Name = "GateBar", Size = Vector3.new(20, 1, 1), Color = Color3.fromRGB(220, 60, 60),
		CFrame = CFrame.new(pos[1], 10, pos[2]),
	})
	label(gateBar, "CHECKPOINT", Color3.fromRGB(255, 120, 120))
	part({
		Name = "Checkpoint" .. i, Size = Vector3.new(2, 2, 2), Transparency = 1,
		CanCollide = false, CFrame = CFrame.new(pos[1], 3, pos[2]), Parent = checkpointsFolder,
	})
end
checkpointsFolder.Parent = Workspace

map.Parent = Workspace

-- NPCs last, once the ground exists for them to stand on.
local npcsFolder = Instance.new("Folder")
npcsFolder.Name = "NPCs"
npcsFolder.Parent = Workspace

local POLICE_COLOR = Color3.fromRGB(25, 60, 140)
makeRig(npcsFolder, "Police1", 60, 0, POLICE_COLOR)
makeRig(npcsFolder, "Police2", 0, 60, POLICE_COLOR)
makeRig(npcsFolder, "Police3", -60, 0, POLICE_COLOR)
makeRig(npcsFolder, "Police4", 0, -60, POLICE_COLOR)

local CIVILIAN_COLOR = Color3.fromRGB(140, 120, 100)
makeRig(npcsFolder, "Civilian1", 30, 30, CIVILIAN_COLOR)
makeRig(npcsFolder, "Civilian2", -30, -30, CIVILIAN_COLOR)
