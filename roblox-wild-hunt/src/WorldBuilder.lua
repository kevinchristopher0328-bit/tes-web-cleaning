-- WorldBuilder (ModuleScript)
-- Location: ServerScriptService > Server > WorldBuilder
-- Builds the low-poly forest from code: ground, paths, trees, rocks, bushes,
-- the five animal zones, invisible borders and lighting.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local WorldBuilder = {}

local rng = Random.new(2024) -- fixed seed = the same forest every time
local HALF = Config.WorldSize / 2

local GRASS = Color3.fromRGB(110, 190, 85)
local DIRT = Color3.fromRGB(190, 150, 100)
local TRUNK = Color3.fromRGB(115, 80, 50)
local LEAF_COLORS = {
	Color3.fromRGB(60, 160, 75),
	Color3.fromRGB(80, 185, 70),
	Color3.fromRGB(45, 135, 85),
	Color3.fromRGB(120, 195, 60),
}

local function makePart(parent, props)
	local part = Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	for key, value in pairs(props) do
		part[key] = value
	end
	part.Parent = parent
	return part
end

-- Decorations that shouldn't block bullets or players.
local function makeDecor(parent, props)
	local part = makePart(parent, props)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

-- Keep trees out of zone centres, paths and the base area.
local function isClear(position)
	if position.Z > 190 then
		return false -- base area
	end
	if math.abs(position.X) < 10 or math.abs(position.Z + 60) < 10 then
		return false -- paths
	end
	for _, zone in ipairs(Config.Zones) do
		local flat = Vector3.new(position.X - zone.Center.X, 0, position.Z - zone.Center.Z)
		if flat.Magnitude < zone.Radius * 0.85 then
			return false
		end
	end
	return true
end

local function buildTree(parent, position)
	local tree = Instance.new("Model")
	tree.Name = "Tree"
	local height = rng:NextNumber(8, 14)
	makePart(tree, {
		Name = "Trunk",
		Size = Vector3.new(1.8, height, 1.8),
		CFrame = CFrame.new(position + Vector3.new(0, height / 2, 0)),
		Color = TRUNK,
		Material = Enum.Material.Wood,
	})
	local leafColor = LEAF_COLORS[rng:NextInteger(1, #LEAF_COLORS)]
	local twist = rng:NextNumber(0, math.pi)
	if rng:NextNumber() < 0.5 then
		-- Pine: three stacked, shrinking, rotated blocks
		for layer = 0, 2 do
			local width = 9 - layer * 2.5
			makeDecor(tree, {
				Name = "Leaves",
				Size = Vector3.new(width, 3.5, width),
				CFrame = CFrame.new(position + Vector3.new(0, height - 2 + layer * 3, 0)) * CFrame.Angles(0, twist + layer * 0.6, 0),
				Color = leafColor,
			})
		end
	else
		-- Round tree: one chunky tilted block plus a smaller one
		makeDecor(tree, {
			Name = "Leaves",
			Size = Vector3.new(9, 7, 9),
			CFrame = CFrame.new(position + Vector3.new(0, height + 1.5, 0)) * CFrame.Angles(0.2, twist, 0.15),
			Color = leafColor,
		})
		makeDecor(tree, {
			Name = "Leaves",
			Size = Vector3.new(5.5, 4.5, 5.5),
			CFrame = CFrame.new(position + Vector3.new(1.5, height + 5, -1)) * CFrame.Angles(0, twist + 0.7, 0.3),
			Color = leafColor:Lerp(Color3.new(1, 1, 1), 0.12),
		})
	end
	tree.Parent = parent
end

local function buildZone(parent, zone)
	-- A slightly lighter circle of grass marks each animal zone
	makeDecor(parent, {
		Name = zone.Name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, zone.Radius * 2, zone.Radius * 2),
		CFrame = CFrame.new(zone.Center + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = GRASS:Lerp(Color3.fromRGB(255, 240, 150), 0.25),
		Material = Enum.Material.Grass,
	})
	-- Floating sign with the zone's name
	local signAnchor = makeDecor(parent, {
		Name = zone.Name .. "Sign",
		Size = Vector3.new(1, 1, 1),
		Transparency = 1,
		CFrame = CFrame.new(zone.Center + Vector3.new(0, 20, 0)),
	})
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(220, 50)
	billboard.MaxDistance = 260
	billboard.LightInfluence = 0
	billboard.Parent = signAnchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = zone.Name .. " (" .. zone.Species .. "s)"
	label.Parent = billboard
end

function WorldBuilder.start()
	local old = Workspace:FindFirstChild("World")
	if old then
		old:Destroy()
	end
	local world = Instance.new("Folder")
	world.Name = "World"
	world.Parent = Workspace

	-- Ground (top surface at Y = 0)
	makePart(world, {
		Name = "Ground",
		Size = Vector3.new(Config.WorldSize, 2, Config.WorldSize),
		CFrame = CFrame.new(0, -1, 0),
		Color = GRASS,
		Material = Enum.Material.Grass,
	})

	-- Dirt paths: one from the bases north, one across the forest
	makeDecor(world, { Name = "PathNS", Size = Vector3.new(12, 0.1, Config.WorldSize - 20), CFrame = CFrame.new(0, 0.03, 0), Color = DIRT, Material = Enum.Material.Ground })
	makeDecor(world, { Name = "PathEW", Size = Vector3.new(Config.WorldSize - 20, 0.1, 12), CFrame = CFrame.new(0, 0.04, -60), Color = DIRT, Material = Enum.Material.Ground })

	-- Spawn point between the bases (BaseManager then moves you to your own base)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "HubSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.CFrame = CFrame.new(0, 0.5, 240)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Parent = world

	-- Zones
	for _, zone in ipairs(Config.Zones) do
		buildZone(world, zone)
	end

	-- Trees, rocks and bushes
	local trees = Instance.new("Folder")
	trees.Name = "Trees"
	trees.Parent = world
	local placed, attempts = 0, 0
	while placed < 230 and attempts < 3000 do
		attempts += 1
		local position = Vector3.new(rng:NextNumber(-HALF + 8, HALF - 8), 0, rng:NextNumber(-HALF + 8, HALF - 8))
		if isClear(position) then
			buildTree(trees, position)
			placed += 1
		end
	end

	for _ = 1, 60 do
		local position = Vector3.new(rng:NextNumber(-HALF + 10, HALF - 10), 0, rng:NextNumber(-HALF + 10, 180))
		local size = rng:NextNumber(2, 6)
		makePart(world, {
			Name = "Rock",
			Size = Vector3.new(size, size * 0.7, size * 1.2),
			CFrame = CFrame.new(position + Vector3.new(0, size * 0.25, 0)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 3), rng:NextNumber(-0.3, 0.3)),
			Color = Color3.fromRGB(150, 150, 160),
			Material = Enum.Material.Slate,
		})
	end

	for _ = 1, 120 do
		local position = Vector3.new(rng:NextNumber(-HALF + 10, HALF - 10), 0, rng:NextNumber(-HALF + 10, 180))
		local size = rng:NextNumber(2.5, 4.5)
		makeDecor(world, {
			Name = "Bush",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(size, size, size),
			CFrame = CFrame.new(position + Vector3.new(0, size * 0.3, 0)),
			Color = LEAF_COLORS[rng:NextInteger(1, #LEAF_COLORS)],
		})
	end

	-- Invisible walls so nobody walks off the map
	local wallHeight = 80
	for _, info in ipairs({
		{ Vector3.new(Config.WorldSize, wallHeight, 2), Vector3.new(0, wallHeight / 2, -HALF) },
		{ Vector3.new(Config.WorldSize, wallHeight, 2), Vector3.new(0, wallHeight / 2, HALF) },
		{ Vector3.new(2, wallHeight, Config.WorldSize), Vector3.new(-HALF, wallHeight / 2, 0) },
		{ Vector3.new(2, wallHeight, Config.WorldSize), Vector3.new(HALF, wallHeight / 2, 0) },
	}) do
		makePart(world, { Name = "Border", Size = info[1], CFrame = CFrame.new(info[2]), Transparency = 1 })
	end

	-- Bright, colourful lighting
	Lighting.ClockTime = 14
	Lighting.Brightness = 2.5
	Lighting.GlobalShadows = true
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 160)
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.3
		atmosphere.Haze = 1
		atmosphere.Color = Color3.fromRGB(200, 225, 255)
		atmosphere.Parent = Lighting
	end
end

return WorldBuilder
