-- AnimalSpawner (ModuleScript)
-- Location: ServerScriptService > Server > AnimalSpawner
-- Keeps each zone filled with animals, rolls their rarity and size,
-- and moves them with a simple "walk to a random spot, pause, repeat" loop.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local AnimalModels = require(script.Parent:WaitForChild("AnimalModels"))

local AnimalSpawner = {}

local rng = Random.new()
local animals = {}    -- [animalId] = info table
local zoneCounts = {} -- [zoneIndex] = animals alive in that zone
local nextId = 0
local folder

local function randomPointInZone(zone)
	local angle = rng:NextNumber(0, math.pi * 2)
	local distance = math.sqrt(rng:NextNumber()) * zone.Radius
	return zone.Center + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
end

-- Floating tag: rarity (coloured) + species. The client fills in "Lock" for animals
-- the local player's rifle is too weak for.
local function addTag(model, speciesName, rarity)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Tag"
	billboard.Adornee = model:FindFirstChild("Head")
	billboard.Size = UDim2.fromOffset(170, 66)
	billboard.ExtentsOffsetWorldSpace = Vector3.new(0, 1.2, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = Config.LabelDistance
	billboard.LightInfluence = 0

	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = billboard

	local function line(name, text, color, height, order)
		local label = Instance.new("TextLabel")
		label.Name = name
		label.Size = UDim2.new(1, 0, 0, height)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.FredokaOne
		label.TextScaled = true
		label.Text = text
		label.TextColor3 = color
		label.TextStrokeTransparency = 0.2
		label.LayoutOrder = order
		label.Parent = billboard
		return label
	end
	local lock = line("Lock", "", Color3.fromRGB(255, 110, 110), 18, 1)
	lock.Visible = false
	line("Rarity", rarity.Name, rarity.Color, 26, 2)
	line("Species", speciesName, Color3.new(1, 1, 1), 18, 3)

	billboard.Parent = model
end

local function spawnAnimal(zoneIndex)
	local zone = Config.Zones[zoneIndex]
	if zoneCounts[zoneIndex] >= zone.MaxAnimals then
		return
	end
	local species = Config.Species[zone.Species]
	local rarity = Config.rollRarity(rng)
	local size = math.floor(rng:NextNumber(0.85, 1.25) * rarity.SizeBonus * 100 + 0.5) / 100

	local model, groundOffset = AnimalModels.build(zone.Species, rarity.Name, size, true)
	nextId += 1
	local id = "A" .. nextId
	model.Name = rarity.Name .. zone.Species
	model:SetAttribute("AnimalId", id)
	model:SetAttribute("Species", zone.Species)
	model:SetAttribute("Rarity", rarity.Name)
	addTag(model, zone.Species, rarity)

	local info = {
		Id = id,
		Model = model,
		Body = model.PrimaryPart,
		Species = zone.Species,
		Rarity = rarity.Name,
		Size = size,
		Zone = zoneIndex,
		GroundOffset = groundOffset,
		Position = randomPointInZone(zone),
		Heading = rng:NextNumber(0, math.pi * 2),
		Speed = species.Speed,
		Target = nil,
		WaitUntil = os.clock() + rng:NextNumber(0, 3),
	}
	info.Body.CFrame = CFrame.new(info.Position + Vector3.new(0, groundOffset, 0)) * CFrame.Angles(0, info.Heading, 0)
	model.Parent = folder

	animals[id] = info
	zoneCounts[zoneIndex] += 1
end

local function updateMovement(deltaTime)
	local now = os.clock()
	for _, info in pairs(animals) do
		if info.Target then
			local delta = info.Target - info.Position
			local distance = delta.Magnitude
			if distance < 0.5 then
				info.Target = nil
				info.WaitUntil = now + rng:NextNumber(1.5, 5)
			else
				info.Position += delta.Unit * math.min(distance, info.Speed * deltaTime)
				info.Heading = math.atan2(-delta.X, -delta.Z) -- face the walking direction
			end
		elseif now >= info.WaitUntil then
			info.Target = randomPointInZone(Config.Zones[info.Zone])
		end

		-- Small hop and waddle while walking
		local hop, pitch, roll = 0, 0, 0
		if info.Target then
			local step = now * info.Speed * 0.9
			hop = math.abs(math.sin(step)) * 0.35 * info.Size
			pitch = math.sin(step * 2) * 0.05
			roll = math.sin(step) * 0.06
		end
		info.Body.CFrame = CFrame.new(info.Position + Vector3.new(0, info.GroundOffset + hop, 0)) * CFrame.Angles(0, info.Heading, 0) * CFrame.Angles(pitch, 0, roll)
	end
end

-- Returns the live animal (or nil if it was already collected).
function AnimalSpawner.get(animalId)
	return animals[animalId]
end

-- Removes the animal from the world and returns its saved record.
function AnimalSpawner.collect(animalId)
	local info = animals[animalId]
	if not info then
		return nil
	end
	animals[animalId] = nil
	zoneCounts[info.Zone] -= 1
	info.Model:Destroy()
	task.delay(Config.RespawnTime, spawnAnimal, info.Zone)
	return Config.makeRecord(info.Species, info.Rarity, info.Size)
end

function AnimalSpawner.start()
	folder = Instance.new("Folder")
	folder.Name = "Animals"
	folder.Parent = Workspace

	for zoneIndex, zone in ipairs(Config.Zones) do
		zoneCounts[zoneIndex] = 0
		for _ = 1, zone.MaxAnimals do
			spawnAnimal(zoneIndex)
		end
	end

	RunService.Heartbeat:Connect(updateMovement)
end

return AnimalSpawner
