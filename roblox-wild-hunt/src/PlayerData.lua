-- PlayerData (ModuleScript)
-- Location: ServerScriptService > Server > PlayerData
-- Loads and saves each player's progress with DataStores and mirrors it onto
-- Player attributes, which the client UI reads.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local Remotes = require(script.Parent:WaitForChild("Remotes"))

local PlayerData = {}

local AUTOSAVE_SECONDS = 120

-- GetDataStore errors in places that were never published, so guard it.
local storeOk, store = pcall(function()
	return DataStoreService:GetDataStore(Config.DataStoreName)
end)
if not storeOk then
	warn("[PlayerData] DataStores unavailable: " .. tostring(store))
	store = nil
end
local profiles = {}  -- [player] = data table
local noSave = {}    -- [player] = true if loading failed (never overwrite a save we couldn't read)

local loadedEvent = Instance.new("BindableEvent")
PlayerData.Loaded = loadedEvent.Event -- fires (player, data) once a player's data is ready

local function defaultData()
	return {
		Coins = Config.StartingCoins,
		RifleLevel = 1,
		Carried = {},     -- animals in your bag (list of records)
		Displayed = {},   -- animals on your pedestals (list of records)
		Discovered = {},  -- ["Deer_Rare"] = true, for the collection index
	}
end

local function keyFor(player)
	return "player_" .. player.UserId
end

function PlayerData.get(player)
	return profiles[player]
end

-- Push everything to attributes + leaderstats (call after any change).
function PlayerData.sync(player)
	local data = profiles[player]
	if not data then
		return
	end
	player:SetAttribute("Coins", data.Coins)
	player:SetAttribute("RifleLevel", data.RifleLevel)
	player:SetAttribute("Carried", HttpService:JSONEncode(data.Carried))
	player:SetAttribute("Displayed", HttpService:JSONEncode(data.Displayed))
	player:SetAttribute("Discovered", HttpService:JSONEncode(data.Discovered))
	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats then
		leaderstats.Coins.Value = data.Coins
	end
end

-- Cheap update for the once-per-second income tick.
function PlayerData.addCoins(player, amount)
	local data = profiles[player]
	if not data then
		return
	end
	data.Coins += amount
	player:SetAttribute("Coins", data.Coins)
	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats then
		leaderstats.Coins.Value = data.Coins
	end
end

local function save(player)
	local data = profiles[player]
	if not data or noSave[player] or not store then
		return
	end
	local ok, err = pcall(function()
		store:UpdateAsync(keyFor(player), function()
			return data
		end)
	end)
	if not ok then
		warn("[PlayerData] Save failed for " .. player.Name .. ": " .. tostring(err))
	end
end

local function load(player)
	local ok, result = false, "DataStores unavailable"
	if store then
		ok, result = pcall(function()
			return store:GetAsync(keyFor(player))
		end)
	end
	if not player.Parent then
		return -- left while loading
	end

	local data
	if ok and type(result) == "table" then
		data = result
		for key, value in pairs(defaultData()) do -- fill in any new fields
			if data[key] == nil then
				data[key] = value
			end
		end
	else
		data = defaultData()
		if not ok then
			noSave[player] = true
			warn("[PlayerData] Load failed for " .. player.Name .. ": " .. tostring(result))
			task.delay(4, function()
				if player.Parent then
					local hint = RunService:IsStudio()
						and "Saving is off: publish the game and turn on 'Enable Studio Access to API Services'."
						or "Couldn't load your save. Progress this session won't be saved."
					Remotes.notify(player, hint, "warn")
				end
			end)
		end
	end
	profiles[player] = data

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local coins = Instance.new("NumberValue")
	coins.Name = "Coins"
	coins.Parent = leaderstats
	leaderstats.Parent = player

	PlayerData.sync(player)
	loadedEvent:Fire(player, data)
end

function PlayerData.start()
	Players.PlayerAdded:Connect(load)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(load, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		save(player)
		profiles[player] = nil
		noSave[player] = nil
	end)

	-- Autosave
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for player in pairs(profiles) do
				task.spawn(save, player)
			end
		end
	end)

	-- Save everyone when the server shuts down
	game:BindToClose(function()
		local pending = 0
		for player in pairs(profiles) do
			pending += 1
			task.spawn(function()
				save(player)
				pending -= 1
			end)
		end
		local started = os.clock()
		while pending > 0 and os.clock() - started < 25 do
			task.wait(0.1)
		end
	end)
end

return PlayerData
