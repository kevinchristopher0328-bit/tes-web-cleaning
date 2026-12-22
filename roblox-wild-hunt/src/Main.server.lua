-- Main (Script)
-- Location: ServerScriptService > Main
-- Starts every server module in the right order. Modules you haven't added yet
-- are skipped with a warning, so you can test after every step of the guide.

local Server = script.Parent:WaitForChild("Server")

-- PlayerData must be last: the others listen for "player data loaded" first.
local START_ORDER = { "WorldBuilder", "AnimalSpawner", "BaseManager", "RifleService", "PlayerData" }

for _, moduleName in ipairs(START_ORDER) do
	local module = Server:FindFirstChild(moduleName)
	if module then
		require(module).start()
		print("[Main] Started " .. moduleName)
	else
		warn("[Main] Not added yet (that's fine while you build): " .. moduleName)
	end
end
