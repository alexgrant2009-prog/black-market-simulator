-- WorldUtil
-- Place as ModuleScript inside ReplicatedStorage/Modules
-- Shared world queries: hideout safe zones and district lookup.
-- Works on both server and client (zones are plain parts in Workspace).

local Workspace = game:GetService("Workspace")

local WorldUtil = {}

local function pointInPart(part, position, verticalSlack)
	local rel = part.CFrame:PointToObjectSpace(position)
	local half = part.Size * 0.5
	return math.abs(rel.X) <= half.X
		and math.abs(rel.Y) <= half.Y + (verticalSlack or 5)
		and math.abs(rel.Z) <= half.Z
end

-- True if the character is inside any HideoutZone part under Workspace.Hideouts.
function WorldUtil.IsInHideout(character)
	local hideoutsFolder = Workspace:FindFirstChild("Hideouts")
	if not hideoutsFolder then return false end
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end
	for _, zone in ipairs(hideoutsFolder:GetDescendants()) do
		if zone:IsA("BasePart") and zone.Name == "HideoutZone" then
			if pointInPart(zone, hrp.Position) then
				return true
			end
		end
	end
	return false
end

-- Returns the district key (e.g. "Slums") at a world position, or nil.
-- District zones are parts under Workspace.Districts with a "District" attribute.
function WorldUtil.GetDistrictAt(position)
	local districtsFolder = Workspace:FindFirstChild("Districts")
	if not districtsFolder then return nil end
	for _, zone in ipairs(districtsFolder:GetChildren()) do
		if zone:IsA("BasePart") then
			local district = zone:GetAttribute("District")
			if district and pointInPart(zone, position, 50) then
				return district
			end
		end
	end
	return nil
end

-- District the character is currently standing in, or nil.
function WorldUtil.GetCharacterDistrict(character)
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil end
	return WorldUtil.GetDistrictAt(hrp.Position)
end

return WorldUtil
