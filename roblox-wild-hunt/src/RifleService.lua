-- RifleService (ModuleScript)
-- Location: ServerScriptService > Server > RifleService
-- Gives players their rifle, checks every shot on the server (never trust the
-- client), collects animals, and sells rifle upgrades.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local AnimalSpawner = require(script.Parent:WaitForChild("AnimalSpawner"))
local Remotes = require(script.Parent:WaitForChild("Remotes"))
local ModelLibrary = require(script.Parent:WaitForChild("ModelLibrary"))

local RifleService = {}

local lastShot = {} -- [player] = os.clock() of last accepted shot

local function weldedPart(tool, handle, name, size, offset, color, material)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = handle.CFrame * offset
	part.Color = color
	part.Material = material
	part.CanCollide = false
	part.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = part
	weld.Parent = part
	part.Parent = tool
	return part
end

-- Rifle made from an imported 3D model. The Handle is an invisible part in the
-- hand, and "Barrel" an invisible part whose front marks the muzzle (the client
-- draws the bullet trail from there). Returns false if it wasn't imported.
local function buildMeshRifle(tool, info)
	local mesh, turn, size = ModelLibrary.get("Rifle" .. info.Level, info.ModelLength)
	if not mesh then
		return false
	end
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.3, 0.3, 0.3)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.Massless = true
	handle.CFrame = CFrame.new()
	handle.Parent = tool

	local center = CFrame.new(-size * info.Grip)
	mesh.Name = "Mesh"
	mesh.CFrame = center * turn
	mesh.Anchored = false
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = mesh
	weld.Parent = mesh
	mesh.Parent = tool

	local barrel = weldedPart(tool, handle, "Barrel", Vector3.new(0.1, 0.1, 0.2),
		center * CFrame.new(0, size.Y * info.MuzzleY, -size.Z / 2 + 0.1), info.Color, Enum.Material.Metal)
	barrel.Transparency = 1
	return true
end

local function buildRifle(level)
	local info = Config.Rifles[level]
	local tool = Instance.new("Tool")
	tool.Name = "Rifle"
	tool.ToolTip = info.Name .. " (Lv " .. level .. ")"
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("Level", level)
	-- Hold it a little in front of the hand. If it looks wrong on your
	-- character, tweak these numbers.
	tool.Grip = CFrame.new(0, -0.3, 0.4)
	if buildMeshRifle(tool, info) then
		tool.Grip = CFrame.new()
		return tool
	end

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 0.8, 1.6) -- the stock
	handle.Color = Color3.fromRGB(115, 75, 45)
	handle.Material = Enum.Material.Wood
	handle.CanCollide = false
	handle.Massless = true
	handle.CFrame = CFrame.new()
	handle.Parent = tool

	weldedPart(tool, handle, "Barrel", Vector3.new(0.25, 0.25, 3), CFrame.new(0, 0.2, -2.2), info.Color, Enum.Material.Metal)
	weldedPart(tool, handle, "Scope", Vector3.new(0.3, 0.3, 1), CFrame.new(0, 0.55, -0.6), Color3.fromRGB(40, 40, 45), Enum.Material.Metal)

	return tool
end

function RifleService.giveRifle(player, level)
	for _, container in ipairs({ player:FindFirstChild("Backpack"), player:FindFirstChild("StarterGear"), player.Character }) do
		if container then
			local old = container:FindFirstChild("Rifle")
			if old then
				old:Destroy()
			end
		end
	end
	buildRifle(level).Parent = player:WaitForChild("Backpack")
	buildRifle(level).Parent = player:WaitForChild("StarterGear") -- comes back after respawning
end

local function onShoot(player, animalId)
	if typeof(animalId) ~= "string" or #animalId > 20 then
		return
	end
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local rifle = Config.Rifles[data.RifleLevel]

	-- Fire-rate limit (with a little tolerance for lag)
	local now = os.clock()
	if lastShot[player] and now - lastShot[player] < rifle.Cooldown * 0.8 then
		return
	end
	lastShot[player] = now

	-- Must be alive and holding the rifle
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not head or not humanoid or humanoid.Health <= 0 or not character:FindFirstChild("Rifle") then
		return
	end

	local animal = AnimalSpawner.get(animalId)
	if not animal then
		return -- already collected by someone else
	end

	-- Range check (+15 studs tolerance because the animal keeps moving)
	local targetPosition = animal.Body.Position
	local toTarget = targetPosition - head.Position
	if toTarget.Magnitude > rifle.Range + 15 then
		Remotes.notify(player, "Too far away! Get closer.", "warn")
		return
	end

	-- Line-of-sight check: nothing solid between you and the animal
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local result = Workspace:Raycast(head.Position, toTarget, params)
	if result and not result.Instance:IsDescendantOf(animal.Model) then
		Remotes.notify(player, "No clear shot!", "warn")
		return
	end

	-- Rifle too weak for this rarity: the animal stays in the world
	if not Config.canCollect(data.RifleLevel, animal.Rarity) then
		local needed = Config.RarityByName[animal.Rarity].MinRifle
		Remotes.notify(player, ("%s %s! Requires Level %d rifle."):format(animal.Rarity, animal.Species, needed), "locked")
		return
	end

	if #data.Carried >= Config.CarryLimit then
		Remotes.notify(player, ("Bag full (%d/%d)! Return to your lodge to drop off animals."):format(#data.Carried, Config.CarryLimit), "warn")
		return
	end

	local record = AnimalSpawner.collect(animalId)
	if not record then
		return
	end
	table.insert(data.Carried, record)
	local key = record.Species .. "_" .. record.Rarity
	local isNew = not data.Discovered[key]
	data.Discovered[key] = true
	PlayerData.sync(player)

	Remotes.Reveal:FireClient(player, record, isNew)
	Remotes.notify(player, ("Collected %s %s (+%s/s). Bag %d/%d"):format(record.Rarity, record.Species, Config.formatNumber(record.Income), #data.Carried, Config.CarryLimit), "success")
end

local function onBuyRifle(player, level)
	if typeof(level) ~= "number" then
		return false, "Invalid request."
	end
	local data = PlayerData.get(player)
	if not data then
		return false, "Still loading, try again."
	end
	local info = Config.Rifles[level]
	if not info then
		return false, "Invalid request."
	end
	if level <= data.RifleLevel then
		return false, "You already own this rifle."
	end
	if level ~= data.RifleLevel + 1 then
		return false, ("Buy the Level %d rifle first."):format(data.RifleLevel + 1)
	end
	if data.Coins < info.Price then
		return false, ("You need %s more coins."):format(Config.formatNumber(info.Price - data.Coins))
	end

	data.Coins -= info.Price
	data.RifleLevel = level
	PlayerData.sync(player)
	RifleService.giveRifle(player, level)
	return true, ("Unlocked the %s! You can now collect %s animals."):format(info.Name, Config.unlockText(level))
end

function RifleService.start()
	Remotes.Shoot.OnServerEvent:Connect(onShoot)
	Remotes.BuyRifle.OnServerInvoke = onBuyRifle

	PlayerData.Loaded:Connect(function(player, data)
		RifleService.giveRifle(player, data.RifleLevel)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastShot[player] = nil
	end)
end

return RifleService
