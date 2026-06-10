-- Generated test bundle: Roblox stubs + module sources + assertions.
local __sources = {}
local __loaded = {}

local moduleFolder = {}
moduleFolder.WaitForChild = function(_, name) return { __module = name } end
moduleFolder.FindFirstChild = moduleFolder.WaitForChild

local replicatedStorage = {
	WaitForChild = function(_, name)
		if name == "Modules" then return moduleFolder end
		return nil
	end,
	FindFirstChild = function(_, name)
		if name == "Modules" then return moduleFolder end
		return nil
	end,
}

game = {
	GetService = function(_, serviceName)
		if serviceName == "ReplicatedStorage" then return replicatedStorage end
		if serviceName == "Workspace" then
			return { FindFirstChild = function() return nil end }
		end
		error("unexpected service " .. serviceName)
	end,
}

task = {
	spawn = function() end,
	wait = function() end,
	delay = function() end,
}

require = function(target)
	if type(target) == "table" and target.__module then
		local name = target.__module
		if __loaded[name] == nil then
			__loaded[name] = __sources[name]()
		end
		return __loaded[name]
	end
	error("unexpected require")
end
