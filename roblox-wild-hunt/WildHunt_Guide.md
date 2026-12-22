# Wild Hunt: open-world animal hunting prototype (Roblox Studio guide)

A playable first version of the core loop: **explore → spot → shoot → reveal → bring home → earn → upgrade**.
Everything (forest, animals, bases, rifle, menus) is built by scripts, so you only create a few folders and paste code.
"Wild Hunt" is a placeholder name.

## About the reference game

I couldn't open the Roblox page from my environment, so this is built from your brief. Assumptions:

- **Core loop of the reference:** shoot animals, send them to your base, earn passive income from them, buy better guns to reach rarer animals. Here, the difference is you walk the forest to find them.
- **Any species can roll any rarity.** Rarity is rolled when an animal spawns. Size is random, and rarer animals are a bit bigger.
- **Income = coins per second** from each animal on display, paid only while you're online.
- **Bag holds 3 animals.** When it's full you have to go home, which is what "bring it back to the base" means here.
- **Base shows your best 8 animals.** When it's full, dropping off a new animal sells the weakest one automatically (for 30 seconds of its income). No selling menu yet.
- **Up to 6 players per server**, each with their own base.
- **Prices are guesses** tuned so a test run reaches Level 5 in roughly 15–25 minutes. Every number is in `GameConfig`.

## Development plan

| Step | What you add | What you can test |
|---|---|---|
| 0 | Studio setup + folders | Empty place, ready |
| 1 | `GameConfig`, `Main`, `WorldBuilder` | Walk around a colourful low-poly forest with 5 signed zones |
| 2 | `AnimalModels`, `AnimalSpawner` | Animals wander in their zones with coloured rarity tags |
| 3 | `Remotes`, `PlayerData`, `BaseManager` | You spawn at your own lodge, coins on the leaderboard, saving |
| 4 | `RifleService`, `RifleClient` | Shoot animals, "Requires Level X rifle", drop off at base, passive income |
| 5 | `HUD` | Coin counter, Shop, Collection, rarity reveal, messages, home marker |
| 6 | Playtest checklist | PC, mobile emulator, 2 players, saving |

**Saved for later:** more biomes, vehicles, trading, multiplayer competitions, sounds, offline earnings.

## Final folder structure

```
Workspace                      (the scripts fill this in when you press Play)
ReplicatedStorage
└── Shared                     Folder
    └── GameConfig             ModuleScript
ServerScriptService
├── Main                       Script
└── Server                     Folder
    ├── WorldBuilder           ModuleScript
    ├── AnimalModels           ModuleScript
    ├── AnimalSpawner          ModuleScript
    ├── Remotes                ModuleScript
    ├── PlayerData             ModuleScript
    ├── BaseManager            ModuleScript
    └── RifleService           ModuleScript
StarterPlayer
└── StarterPlayerScripts
    ├── RifleClient            LocalScript
    └── HUD                    LocalScript
```

**Names must match exactly**, including capital letters: scripts find each other by name.

How to add an object: in the **Explorer** window, hover over the parent (for example `ServerScriptService`), click the **+**, type the class (`Folder`, `Script`, `ModuleScript` or `LocalScript`), then press F2 to rename it. When you paste code, **replace everything** already in the script (the default `print("Hello world!")` or `local module = {}`).

---

## Step 0: Set up the place

1. Open Roblox Studio and choose **New → Baseplate**.
2. In the Explorer, delete **Workspace → Baseplate** and **Workspace → SpawnLocation**. The scripts build their own ground and spawn.
3. Create the folders: `ReplicatedStorage → Shared` (Folder) and `ServerScriptService → Server` (Folder).
4. (Optional, needed for saving) **File → Publish to Roblox**, then **Home → Game Settings → Security → turn on "Enable Studio Access to API Services"** and Save. Without this the game still works, it just doesn't save, and the Output says so.
5. Open **View → Output**. All messages and errors appear there.

---

## Step 1: Config and the forest

### 1a. `ReplicatedStorage → Shared → GameConfig` (ModuleScript)

All the tunable numbers: rarities, species, zones, rifles, prices. Both the server and the players' devices read it.

```lua
-- GameConfig (ModuleScript)
-- Location: ReplicatedStorage > Shared > GameConfig
-- Every number you may want to tune lives here. Server AND client read it.

local Config = {}

Config.DataStoreName = "WildHunt_PlayerData_v1"
Config.StartingCoins = 0
Config.CarryLimit = 3        -- animals you can carry before you must return to base
Config.DisplaySlots = 8      -- pedestals at your base
Config.SellSeconds = 30      -- when your base is full, the weakest animal sells for this many seconds of its income
Config.RespawnTime = 8       -- seconds before a collected animal is replaced
Config.LabelDistance = 150   -- how far away (studs) you can see an animal's rarity tag

-- Rarities, from most to least common.
-- Weight = spawn chance, Multiplier = income boost, MinRifle = rifle level needed to collect.
Config.Rarities = {
	{ Name = "Common",    Weight = 50, Multiplier = 1,  SizeBonus = 1.00, MinRifle = 1, Color = Color3.fromRGB(210, 210, 210) },
	{ Name = "Uncommon",  Weight = 26, Multiplier = 2,  SizeBonus = 1.05, MinRifle = 1, Color = Color3.fromRGB(95, 225, 95) },
	{ Name = "Rare",      Weight = 13, Multiplier = 5,  SizeBonus = 1.10, MinRifle = 2, Color = Color3.fromRGB(70, 155, 255) },
	{ Name = "Epic",      Weight = 7,  Multiplier = 12, SizeBonus = 1.20, MinRifle = 3, Color = Color3.fromRGB(185, 95, 255) },
	{ Name = "Legendary", Weight = 3,  Multiplier = 30, SizeBonus = 1.30, MinRifle = 4, Color = Color3.fromRGB(255, 190, 40) },
	{ Name = "Mythic",    Weight = 1,  Multiplier = 80, SizeBonus = 1.45, MinRifle = 5, Color = Color3.fromRGB(255, 60, 125) },
}
Config.RarityByName = {}
for index, rarity in ipairs(Config.Rarities) do
	rarity.Order = index
	Config.RarityByName[rarity.Name] = rarity
end

-- Species. BaseIncome = coins per second at Common rarity and size 1.0. BaseWeight is in kg.
Config.Species = {
	Rabbit = { BaseIncome = 1, BaseWeight = 2,   Speed = 9 },
	Fox    = { BaseIncome = 2, BaseWeight = 7,   Speed = 11 },
	Deer   = { BaseIncome = 3, BaseWeight = 70,  Speed = 10 },
	Boar   = { BaseIncome = 4, BaseWeight = 90,  Speed = 7 },
	Bear   = { BaseIncome = 6, BaseWeight = 300, Speed = 5 },
}
Config.SpeciesOrder = { "Rabbit", "Fox", "Deer", "Boar", "Bear" }

-- Fixed spawn areas. Cheap animals near the bases (south), valuable ones deep in the forest (north).
Config.Zones = {
	{ Name = "Bunny Meadow",  Species = "Rabbit", Center = Vector3.new(0, 0, 110),     Radius = 40, MaxAnimals = 6 },
	{ Name = "Fox Hollow",    Species = "Fox",    Center = Vector3.new(-160, 0, 60),   Radius = 35, MaxAnimals = 5 },
	{ Name = "Deer Clearing", Species = "Deer",   Center = Vector3.new(160, 0, 60),    Radius = 40, MaxAnimals = 5 },
	{ Name = "Boar Thicket",  Species = "Boar",   Center = Vector3.new(-130, 0, -150), Radius = 35, MaxAnimals = 4 },
	{ Name = "Bear Ridge",    Species = "Bear",   Center = Vector3.new(130, 0, -170),  Radius = 35, MaxAnimals = 4 },
}

-- World layout
Config.WorldSize = 600       -- the forest is 600 x 600 studs, centred on (0, 0, 0)
Config.PlotSize = 56
Config.BasePlots = {         -- one personal base per player (so max 6 players per server)
	Vector3.new(-200, 0, 235),
	Vector3.new(-120, 0, 235),
	Vector3.new(-40, 0, 235),
	Vector3.new(40, 0, 235),
	Vector3.new(120, 0, 235),
	Vector3.new(200, 0, 235),
}

-- Rifles. Range is in studs, Cooldown in seconds between shots.
Config.Rifles = {
	{ Level = 1, Name = "Rusty Rifle",  Price = 0,      Range = 160, Cooldown = 1.0, Color = Color3.fromRGB(120, 120, 120) },
	{ Level = 2, Name = "Ranger Rifle", Price = 300,    Range = 200, Cooldown = 0.9, Color = Color3.fromRGB(70, 155, 255) },
	{ Level = 3, Name = "Hunter Rifle", Price = 3000,   Range = 240, Cooldown = 0.8, Color = Color3.fromRGB(185, 95, 255) },
	{ Level = 4, Name = "Golden Rifle", Price = 30000,  Range = 280, Cooldown = 0.7, Color = Color3.fromRGB(255, 190, 40) },
	{ Level = 5, Name = "Mythic Rifle", Price = 250000, Range = 320, Cooldown = 0.6, Color = Color3.fromRGB(255, 60, 125) },
}

-- Picks a random rarity using the weights above.
function Config.rollRarity(rng)
	local total = 0
	for _, rarity in ipairs(Config.Rarities) do
		total += rarity.Weight
	end
	local roll = rng:NextNumber(0, total)
	for _, rarity in ipairs(Config.Rarities) do
		roll -= rarity.Weight
		if roll <= 0 then
			return rarity
		end
	end
	return Config.Rarities[1]
end

function Config.canCollect(rifleLevel, rarityName)
	local rarity = Config.RarityByName[rarityName]
	return rarity ~= nil and rifleLevel >= rarity.MinRifle
end

-- "Common & Uncommon" for level 1, "Rare" for level 2, ...
function Config.unlockText(level)
	local names = {}
	for _, rarity in ipairs(Config.Rarities) do
		if rarity.MinRifle == level then
			table.insert(names, rarity.Name)
		end
	end
	return table.concat(names, " & ")
end

-- Builds the saved data for one collected animal.
function Config.makeRecord(speciesName, rarityName, size)
	local species = Config.Species[speciesName]
	local rarity = Config.RarityByName[rarityName]
	return {
		Species = speciesName,
		Rarity = rarityName,
		Size = size,
		Weight = math.floor(species.BaseWeight * size ^ 3 * 10 + 0.5) / 10,
		Income = math.max(1, math.floor(species.BaseIncome * rarity.Multiplier * size + 0.5)),
	}
end

-- 1234567 -> "1.2M", 12345 -> "12,345"
function Config.formatNumber(n)
	n = math.floor(n or 0)
	if n >= 1e9 then
		return string.format("%.1fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	end
	local formatted = tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if formatted:sub(1, 1) == "," then
		formatted = formatted:sub(2)
	end
	return formatted
end

return Config
```

### 1b. `ServerScriptService → Main` (Script)

Starts the server modules in order and skips any you haven't added yet, so you can test after each step.

```lua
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
```

### 1c. `ServerScriptService → Server → WorldBuilder` (ModuleScript)

```lua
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
```

### Test step 1

Press **Play** (F5). You should see:
- A bright grass forest with blocky trees, rocks, bushes and two dirt paths.
- Five lighter circles with floating signs (Bunny Meadow near the start, Bear Ridge furthest north).
- In Output: `[Main] Started WorldBuilder`, plus yellow "Not added yet" warnings. Those are expected for now.

Press **Stop** before continuing. (Changes made while playing are lost.)

---

## Step 2: Animals

### 2a. `ServerScriptService → Server → AnimalModels` (ModuleScript)

Builds the 5 species out of blocks. Rare+ animals glow, Epic+ sparkle, Legendary/Mythic are tinted, and Mythic bodies are neon.

```lua
-- AnimalModels (ModuleScript)
-- Location: ServerScriptService > Server > AnimalModels
-- Builds blocky low-poly animals out of Parts, so you don't need any models.
-- Each animal faces -Z (its head is at the front).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local AnimalModels = {}

-- Shape of each species. Offsets on "Head" are relative to the head centre,
-- offsets on "Body" are relative to the body centre. -Z is forward, +Y is up.
local SPECS = {
	Rabbit = {
		Main = Color3.fromRGB(225, 215, 195), Accent = Color3.fromRGB(255, 255, 255),
		Body = Vector3.new(1.6, 1.4, 2.2), Head = Vector3.new(1.2, 1.1, 1.1), Leg = Vector3.new(0.45, 0.5, 0.45),
		HeadLift = 0.1,
		Extras = {
			{ On = "Head", Size = Vector3.new(0.3, 1.3, 0.2), Offset = Vector3.new(-0.3, 1.1, 0.2), Color = "Main" },
			{ On = "Head", Size = Vector3.new(0.3, 1.3, 0.2), Offset = Vector3.new(0.3, 1.1, 0.2), Color = "Main" },
			{ On = "Body", Size = Vector3.new(0.6, 0.6, 0.6), Offset = Vector3.new(0, 0.2, 1.2), Color = "Accent" },
		},
	},
	Fox = {
		Main = Color3.fromRGB(235, 125, 45), Accent = Color3.fromRGB(255, 250, 240),
		Body = Vector3.new(1.4, 1.3, 2.8), Head = Vector3.new(1.2, 1.1, 1.2), Leg = Vector3.new(0.4, 1.1, 0.4),
		HeadLift = 0.2,
		Extras = {
			{ On = "Head", Size = Vector3.new(0.6, 0.5, 0.6), Offset = Vector3.new(0, -0.2, -0.8), Color = "Accent" },
			{ On = "Head", Size = Vector3.new(0.35, 0.6, 0.2), Offset = Vector3.new(-0.35, 0.8, 0.1), Color = "Main" },
			{ On = "Head", Size = Vector3.new(0.35, 0.6, 0.2), Offset = Vector3.new(0.35, 0.8, 0.1), Color = "Main" },
			{ On = "Body", Size = Vector3.new(0.6, 0.6, 2), Offset = Vector3.new(0, 0.3, 2.3), Color = "Main" },
			{ On = "Body", Size = Vector3.new(0.62, 0.62, 0.6), Offset = Vector3.new(0, 0.3, 3.3), Color = "Accent" },
		},
	},
	Deer = {
		Main = Color3.fromRGB(165, 110, 65), Accent = Color3.fromRGB(240, 230, 215),
		Body = Vector3.new(1.8, 1.8, 3.8), Head = Vector3.new(1, 1, 1.4), Leg = Vector3.new(0.4, 2.4, 0.4),
		HeadLift = 1.6,
		Extras = {
			{ On = "Body", Size = Vector3.new(0.8, 1.8, 0.8), Offset = Vector3.new(0, 1.3, -1.6), Color = "Main" },
			{ On = "Head", Size = Vector3.new(0.2, 1.2, 0.2), Offset = Vector3.new(-0.35, 1.0, 0.2), Color = Color3.fromRGB(95, 70, 45) },
			{ On = "Head", Size = Vector3.new(0.2, 1.2, 0.2), Offset = Vector3.new(0.35, 1.0, 0.2), Color = Color3.fromRGB(95, 70, 45) },
			{ On = "Head", Size = Vector3.new(0.9, 0.2, 0.2), Offset = Vector3.new(-0.7, 1.4, 0.2), Color = Color3.fromRGB(95, 70, 45) },
			{ On = "Head", Size = Vector3.new(0.9, 0.2, 0.2), Offset = Vector3.new(0.7, 1.4, 0.2), Color = Color3.fromRGB(95, 70, 45) },
			{ On = "Body", Size = Vector3.new(0.4, 0.4, 0.3), Offset = Vector3.new(0, 0.5, 2.0), Color = "Accent" },
		},
	},
	Boar = {
		Main = Color3.fromRGB(100, 70, 55), Accent = Color3.fromRGB(245, 240, 225),
		Body = Vector3.new(2.2, 2, 3.4), Head = Vector3.new(1.6, 1.5, 1.4), Leg = Vector3.new(0.5, 1, 0.5),
		HeadLift = -0.4,
		Extras = {
			{ On = "Head", Size = Vector3.new(0.9, 0.7, 0.4), Offset = Vector3.new(0, -0.3, -0.85), Color = Color3.fromRGB(210, 145, 135) },
			{ On = "Head", Size = Vector3.new(0.15, 0.55, 0.15), Offset = Vector3.new(-0.35, -0.2, -1.0), Color = "Accent" },
			{ On = "Head", Size = Vector3.new(0.15, 0.55, 0.15), Offset = Vector3.new(0.35, -0.2, -1.0), Color = "Accent" },
			{ On = "Head", Size = Vector3.new(0.4, 0.45, 0.2), Offset = Vector3.new(-0.5, 0.9, 0.2), Color = "Main" },
			{ On = "Head", Size = Vector3.new(0.4, 0.45, 0.2), Offset = Vector3.new(0.5, 0.9, 0.2), Color = "Main" },
			{ On = "Body", Size = Vector3.new(0.4, 0.4, 2.8), Offset = Vector3.new(0, 1.15, 0), Color = Color3.fromRGB(60, 40, 30) },
		},
	},
	Bear = {
		Main = Color3.fromRGB(95, 62, 40), Accent = Color3.fromRGB(60, 40, 28),
		Body = Vector3.new(3, 2.8, 4.6), Head = Vector3.new(2, 1.8, 1.8), Leg = Vector3.new(0.9, 1.6, 0.9),
		HeadLift = 0.2,
		Extras = {
			{ On = "Head", Size = Vector3.new(1, 0.8, 0.6), Offset = Vector3.new(0, -0.3, -1.1), Color = Color3.fromRGB(175, 135, 100) },
			{ On = "Head", Size = Vector3.new(0.4, 0.3, 0.2), Offset = Vector3.new(0, -0.1, -1.45), Color = Color3.fromRGB(20, 20, 20) },
			{ On = "Head", Size = Vector3.new(0.5, 0.5, 0.3), Offset = Vector3.new(-0.7, 1.0, 0.3), Color = "Accent" },
			{ On = "Head", Size = Vector3.new(0.5, 0.5, 0.3), Offset = Vector3.new(0.7, 1.0, 0.3), Color = "Accent" },
		},
	},
}

local function addPart(model, name, size, cframe, color)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.Parent = model
	return part
end

-- Returns: model, groundOffset (how high the Body's centre must be above the ground).
-- movable = true for wild animals (welded so moving the Body moves everything,
-- plus a big invisible hitbox that is easy to hit on mobile).
function AnimalModels.build(speciesName, rarityName, scale, movable)
	local spec = SPECS[speciesName]
	local rarity = Config.RarityByName[rarityName]
	assert(spec and rarity, "Unknown animal: " .. tostring(speciesName) .. " / " .. tostring(rarityName))

	local model = Instance.new("Model")
	model.Name = speciesName

	-- Legendary and Mythic animals get tinted with their rarity colour
	local main = spec.Main
	if rarity.Order >= 5 then
		main = main:Lerp(rarity.Color, 0.55)
	end
	local function colorOf(value)
		if value == "Main" then
			return main
		elseif value == "Accent" then
			return spec.Accent
		end
		return value
	end

	local legHeight = spec.Leg.Y
	local bodyY = legHeight + spec.Body.Y / 2
	local bodyCFrame = CFrame.new(0, bodyY, 0)
	local body = addPart(model, "Body", spec.Body, bodyCFrame, main)

	local headCFrame = bodyCFrame * CFrame.new(0, spec.Body.Y * 0.3 + spec.HeadLift, -(spec.Body.Z / 2 + spec.Head.Z / 2 - 0.2))
	addPart(model, "Head", spec.Head, headCFrame, main)

	-- Eyes
	local eyeSize = math.max(0.15, spec.Head.X * 0.15)
	for _, side in ipairs({ -1, 1 }) do
		addPart(model, "Eye", Vector3.new(eyeSize, eyeSize, 0.1),
			headCFrame * CFrame.new(side * spec.Head.X * 0.25, spec.Head.Y * 0.15, -spec.Head.Z / 2 - 0.02),
			Color3.fromRGB(20, 20, 20))
	end

	-- Legs
	local legColor = main:Lerp(Color3.new(0, 0, 0), 0.15)
	for _, sideX in ipairs({ -1, 1 }) do
		for _, sideZ in ipairs({ -1, 1 }) do
			local x = sideX * (spec.Body.X / 2 - spec.Leg.X / 2)
			local z = sideZ * (spec.Body.Z / 2 - spec.Leg.Z / 2 - 0.15)
			addPart(model, "Leg", spec.Leg, CFrame.new(x, legHeight / 2, z), legColor)
		end
	end

	-- Ears, tails, antlers, tusks...
	for _, extra in ipairs(spec.Extras) do
		local origin = extra.On == "Head" and headCFrame or bodyCFrame
		addPart(model, "Detail", extra.Size, origin * CFrame.new(extra.Offset), colorOf(extra.Color))
	end

	-- Rarity effects
	if rarity.Order >= 3 then -- Rare+: coloured glow
		local light = Instance.new("PointLight")
		light.Color = rarity.Color
		light.Range = 8 + rarity.Order * 2
		light.Brightness = 1.5
		light.Parent = body
	end
	if rarity.Order >= 4 then -- Epic+: sparkles
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = rarity.Color
		sparkles.Parent = body
	end
	if rarity.Order >= 6 then -- Mythic: glowing body
		body.Material = Enum.Material.Neon
	end

	-- Size
	model.PrimaryPart = body
	model:ScaleTo(scale)
	local groundOffset = bodyY * scale

	if movable then
		-- Invisible, generous hitbox so animals are easy to tap/click
		local boxCFrame, boxSize = model:GetBoundingBox()
		local hitbox = addPart(model, "HitBox", boxSize * 1.3, boxCFrame, Color3.new(1, 1, 1))
		hitbox.Transparency = 1

		-- Weld everything to the Body, so moving the Body moves the whole animal
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("BasePart") and part ~= body then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = body
				weld.Part1 = part
				weld.Parent = part
				part.Anchored = false
				part.Massless = true
			end
		end
	end

	return model, groundOffset
end

return AnimalModels
```

### 2b. `ServerScriptService → Server → AnimalSpawner` (ModuleScript)

Fills each zone, rolls rarity and size, and makes animals walk, pause and hop. Fixed zones, no complex AI.

```lua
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

		-- Small hop while walking
		local hop = 0
		if info.Target then
			hop = math.abs(math.sin(now * info.Speed * 0.9)) * 0.35 * info.Size
		end
		info.Body.CFrame = CFrame.new(info.Position + Vector3.new(0, info.GroundOffset + hop, 0)) * CFrame.Angles(0, info.Heading, 0)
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
```

### Test step 2

Press Play and walk north (up the path). Rabbits hop around Bunny Meadow, foxes in Fox Hollow (west), deer in Deer Clearing (east), boars and bears further north. Each animal has a coloured tag (rarity + species) you can see through trees within 150 studs.

---

## Step 3: Save data and personal bases

### 3a. `ServerScriptService → Server → Remotes` (ModuleScript)

Creates the RemoteEvents the client and server use to talk. In Studio it also prints every message to Output, so you can test before the HUD exists.

```lua
-- Remotes (ModuleScript)
-- Location: ServerScriptService > Server > Remotes
-- Creates the RemoteEvents the client and server talk through
-- (in ReplicatedStorage > Remotes), plus a notify() helper.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local folder = ReplicatedStorage:FindFirstChild("Remotes")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	folder.Parent = ReplicatedStorage
end

local function get(className, name)
	local remote = folder:FindFirstChild(name)
	if not remote then
		remote = Instance.new(className)
		remote.Name = name
		remote.Parent = folder
	end
	return remote
end

local Remotes = {
	Shoot = get("RemoteEvent", "Shoot"),           -- client -> server: "I shot this animal"
	Notify = get("RemoteEvent", "Notify"),         -- server -> client: show a message
	Reveal = get("RemoteEvent", "Reveal"),         -- server -> client: show the rarity reveal card
	BuyRifle = get("RemoteFunction", "BuyRifle"),  -- client -> server: buy the next rifle
}

-- kind: "info", "success", "warn" or "locked" (changes the message colour)
function Remotes.notify(player, text, kind)
	Remotes.Notify:FireClient(player, text, kind or "info")
	if RunService:IsStudio() then
		print(("[To %s] %s"):format(player.Name, text))
	end
end

return Remotes
```

### 3b. `ServerScriptService → Server → PlayerData` (ModuleScript)

Loads and saves coins, rifle level and animals. If loading fails it never overwrites your save. It copies data onto Player attributes, which the UI reads.

```lua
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
```

### 3c. `ServerScriptService → Server → BaseManager` (ModuleScript)

Builds your lodge (fence, sign, green drop-off pad, 8 pedestals), teleports you there on spawn, handles drop-offs and pays income every second.

```lua
-- BaseManager (ModuleScript)
-- Location: ServerScriptService > Server > BaseManager
-- Gives every player a personal base (lodge) with a drop-off pad and display
-- pedestals, handles dropping off carried animals, and pays passive income.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local AnimalModels = require(script.Parent:WaitForChild("AnimalModels"))
local Remotes = require(script.Parent:WaitForChild("Remotes"))

local BaseManager = {}

local PAD_RADIUS = 6
local plotOwners = {} -- [plotIndex] = player
local bases = {}      -- [player] = base info
local basesFolder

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

local function addBillboard(adornee, text, color, size, maxDistance, alwaysOnTop)
	local billboard = Instance.new("BillboardGui")
	billboard.Adornee = adornee
	billboard.Size = size
	billboard.ExtentsOffsetWorldSpace = Vector3.new(0, 1, 0)
	billboard.MaxDistance = maxDistance
	billboard.AlwaysOnTop = alwaysOnTop or false
	billboard.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = billboard
	billboard.Parent = adornee
	return billboard
end

local function totalIncome(data)
	local total = 0
	for _, record in ipairs(data.Displayed) do
		total += record.Income
	end
	return total
end

local function buildBase(player, plotIndex)
	local center = Config.BasePlots[plotIndex]
	local size = Config.PlotSize
	local model = Instance.new("Model")
	model.Name = "Base_" .. player.UserId

	-- Wooden floor (top surface at Y = 0.4)
	makePart(model, {
		Name = "Floor",
		Size = Vector3.new(size, 0.4, size),
		CFrame = CFrame.new(center + Vector3.new(0, 0.2, 0)),
		Color = Color3.fromRGB(225, 195, 150),
		Material = Enum.Material.WoodPlanks,
	})

	-- Low fence on three sides, with an opening facing the forest (-Z)
	local fenceColor = Color3.fromRGB(150, 100, 60)
	local half = size / 2
	makePart(model, { Name = "Fence", Size = Vector3.new(size, 2, 0.6), CFrame = CFrame.new(center + Vector3.new(0, 1.4, half)), Color = fenceColor, Material = Enum.Material.Wood })
	makePart(model, { Name = "Fence", Size = Vector3.new(0.6, 2, size), CFrame = CFrame.new(center + Vector3.new(-half, 1.4, 0)), Color = fenceColor, Material = Enum.Material.Wood })
	makePart(model, { Name = "Fence", Size = Vector3.new(0.6, 2, size), CFrame = CFrame.new(center + Vector3.new(half, 1.4, 0)), Color = fenceColor, Material = Enum.Material.Wood })
	local sideLength = (size - 16) / 2
	for _, side in ipairs({ -1, 1 }) do
		makePart(model, {
			Name = "Fence",
			Size = Vector3.new(sideLength, 2, 0.6),
			CFrame = CFrame.new(center + Vector3.new(side * (half - sideLength / 2), 1.4, -half)),
			Color = fenceColor,
			Material = Enum.Material.Wood,
		})
	end

	-- Name sign at the back
	local signPost = makePart(model, {
		Name = "Sign",
		Size = Vector3.new(14, 4, 0.6),
		CFrame = CFrame.new(center + Vector3.new(0, 8, half - 1)),
		Color = Color3.fromRGB(120, 80, 45),
		Material = Enum.Material.Wood,
	})
	addBillboard(signPost, player.DisplayName .. "'s Lodge", Color3.fromRGB(255, 235, 170), UDim2.fromOffset(240, 50), 300)

	-- Drop-off pad near the entrance
	local padPosition = center + Vector3.new(0, 0.45, -half + 9)
	local pad = makePart(model, {
		Name = "DepositPad",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, PAD_RADIUS * 2, PAD_RADIUS * 2),
		CFrame = CFrame.new(padPosition) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(90, 220, 120),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		CanCollide = false,
	})
	addBillboard(pad, "Drop off animals here", Color3.new(1, 1, 1), UDim2.fromOffset(180, 30), 60)

	-- Display pedestals: 2 rows of 4 at the back
	local pedestals = {}
	for row = 0, 1 do
		for column = 0, 3 do
			local pedestal = makePart(model, {
				Name = "Pedestal",
				Size = Vector3.new(6, 1.2, 6),
				CFrame = CFrame.new(center + Vector3.new(-18 + column * 12, 1, 6 + row * 12)),
				Color = Color3.fromRGB(170, 170, 180),
				Material = Enum.Material.Slate,
			})
			table.insert(pedestals, pedestal)
		end
	end

	local displays = Instance.new("Folder")
	displays.Name = "Displays"
	displays.Parent = model

	model.Parent = basesFolder

	return {
		PlotIndex = plotIndex,
		Model = model,
		Displays = displays,
		Pedestals = pedestals,
		PadPosition = padPosition,
		SpawnCFrame = CFrame.lookAt(center + Vector3.new(0, 4, -4), center + Vector3.new(0, 4, -20)),
	}
end

-- Rebuild the animals standing on the pedestals.
function BaseManager.refresh(player)
	local base = bases[player]
	local data = PlayerData.get(player)
	if not base or not data then
		return
	end
	base.Displays:ClearAllChildren()
	for index, record in ipairs(data.Displayed) do
		local pedestal = base.Pedestals[index]
		if not pedestal then
			break
		end
		local model, groundOffset = AnimalModels.build(record.Species, record.Rarity, record.Size, false)
		local top = pedestal.Position + Vector3.new(0, pedestal.Size.Y / 2, 0)
		model:PivotTo(CFrame.new(top + Vector3.new(0, groundOffset, 0)))
		local rarity = Config.RarityByName[record.Rarity]
		addBillboard(model:FindFirstChild("Head"), ("%s %s\n+%s/s"):format(record.Rarity, record.Species, Config.formatNumber(record.Income)),
			rarity.Color, UDim2.fromOffset(150, 44), 90)
		model.Parent = base.Displays
	end
	player:SetAttribute("Income", totalIncome(data))
end

local function deposit(player)
	local data = PlayerData.get(player)
	if not data or #data.Carried == 0 then
		return
	end
	local count = #data.Carried
	for _, record in ipairs(data.Carried) do
		table.insert(data.Displayed, record)
	end
	data.Carried = {}

	-- Keep the best animals; sell the weakest if the base is full.
	table.sort(data.Displayed, function(a, b)
		return a.Income > b.Income
	end)
	local soldCount, soldCoins = 0, 0
	while #data.Displayed > Config.DisplaySlots do
		local record = table.remove(data.Displayed)
		soldCount += 1
		soldCoins += record.Income * Config.SellSeconds
	end
	data.Coins += soldCoins

	PlayerData.sync(player)
	BaseManager.refresh(player)
	Remotes.notify(player, ("Dropped off %d animal%s! Income: +%s/s"):format(count, count == 1 and "" or "s", Config.formatNumber(totalIncome(data))), "success")
	if soldCount > 0 then
		Remotes.notify(player, ("Base full: sold %d weakest animal%s for %s coins"):format(soldCount, soldCount == 1 and "" or "s", Config.formatNumber(soldCoins)), "info")
	end
end

local function teleportHome(player)
	local base = bases[player]
	local character = player.Character
	if not base or not character then
		return
	end
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if root and bases[player] == base then
		task.wait() -- let the default spawn finish first
		character:PivotTo(base.SpawnCFrame)
	end
end

local function onPlayerLoaded(player)
	local plotIndex
	for index = 1, #Config.BasePlots do
		if not plotOwners[index] then
			plotIndex = index
			break
		end
	end
	if not plotIndex then
		Remotes.notify(player, "No free base plots on this server.", "warn")
		return
	end
	plotOwners[plotIndex] = player
	bases[player] = buildBase(player, plotIndex)
	BaseManager.refresh(player)

	player.CharacterAdded:Connect(function()
		teleportHome(player)
	end)
	task.spawn(teleportHome, player)
end

local function onPlayerRemoving(player)
	local base = bases[player]
	if base then
		plotOwners[base.PlotIndex] = nil
		base.Model:Destroy()
		bases[player] = nil
	end
end

function BaseManager.start()
	basesFolder = Instance.new("Folder")
	basesFolder.Name = "Bases"
	basesFolder.Parent = Workspace

	PlayerData.Loaded:Connect(onPlayerLoaded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	-- Passive income, once per second
	task.spawn(function()
		while true do
			task.wait(1)
			for player in pairs(bases) do
				local data = PlayerData.get(player)
				if data then
					local income = totalIncome(data)
					if income > 0 then
						PlayerData.addCoins(player, income)
					end
				end
			end
		end
	end)

	-- Drop-off check: standing on your pad empties your bag
	task.spawn(function()
		while true do
			task.wait(0.25)
			for player, base in pairs(bases) do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				if root then
					local offset = root.Position - base.PadPosition
					if Vector3.new(offset.X, 0, offset.Z).Magnitude <= PAD_RADIUS and math.abs(offset.Y) < 8 then
						deposit(player)
					end
				end
			end
		end
	end)
end

return BaseManager
```

### Test step 3

Press Play. You should:
- Spawn inside a wooden lodge with **"YourName's Lodge"** on the sign, facing the forest.
- See **Coins 0** on the leaderboard (top right).
- If you skipped Step 0.4, see an Output message that saving is off. That's fine.

---

## Step 4: The rifle and shooting

### 4a. `ServerScriptService → Server → RifleService` (ModuleScript)

Gives you the rifle and **checks every shot on the server**: alive, holding the rifle, fire rate, range, line of sight, rifle level and bag space. Players can't cheat by sending fake hits. It also sells upgrades.

```lua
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

local function buildRifle(level)
	local info = Config.Rifles[level]
	local tool = Instance.new("Tool")
	tool.Name = "Rifle"
	tool.ToolTip = info.Name .. " (Lv " .. level .. ")"
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("Level", level)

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

	-- Hold it a little in front of the hand. If it looks wrong on your
	-- character, tweak these numbers.
	tool.Grip = CFrame.new(0, -0.3, 0.4)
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
```

### 4b. `StarterPlayer → StarterPlayerScripts → RifleClient` (LocalScript)

Aiming on the player's device. **PC:** click an animal, or hold right-click to scope (first-person zoom) and click to fire at the crosshair. **Phone/tablet:** tap an animal, or press **Scope** and then **FIRE**. It also adds "Needs Lv X rifle" to the tags of animals your rifle is too weak for.

```lua
-- RifleClient (LocalScript)
-- Location: StarterPlayer > StarterPlayerScripts > RifleClient
-- Aiming and shooting on the player's device:
--   * Click / tap an animal to shoot it.
--   * Scope: hold right-click (PC) or press the Scope button (phone/tablet).
--     While scoped you shoot at the crosshair in the middle of the screen.
-- Also shows "Needs Lv X rifle" on animal tags your rifle is too weak for.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ShootRemote = Remotes:WaitForChild("Shoot")

local player = Players.LocalPlayer
local mouse = player:GetMouse()

local NORMAL_FOV = 70
local SCOPE_FOV = 25

local equippedRifle = nil
local scoped = false
local lastShot = 0

---------------------------------------------------------------- UI
local gui = Instance.new("ScreenGui")
gui.Name = "RifleUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true -- so the crosshair is the true centre of the screen
gui.Parent = player:WaitForChild("PlayerGui")

local crosshair = Instance.new("Frame")
crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
crosshair.Position = UDim2.fromScale(0.5, 0.5)
crosshair.Size = UDim2.fromOffset(34, 34)
crosshair.BackgroundTransparency = 1
crosshair.Visible = false
crosshair.Parent = gui
local ring = Instance.new("UIStroke")
ring.Color = Color3.new(1, 1, 1)
ring.Thickness = 2
ring.Parent = crosshair
Instance.new("UICorner", crosshair).CornerRadius = UDim.new(1, 0)
local dot = Instance.new("Frame")
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Position = UDim2.fromScale(0.5, 0.5)
dot.Size = UDim2.fromOffset(6, 6)
dot.BackgroundColor3 = Color3.fromRGB(255, 80, 80)
dot.Parent = crosshair
Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 0)
hint.Position = UDim2.fromScale(0.5, 0.58)
hint.Size = UDim2.fromOffset(420, 28)
hint.BackgroundTransparency = 1
hint.Font = Enum.Font.FredokaOne
hint.TextScaled = true
hint.TextColor3 = Color3.fromRGB(255, 220, 120)
hint.TextStrokeTransparency = 0.3
hint.Text = ""
hint.Parent = gui

local function roundButton(text, position, size, color)
	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = position
	button.Size = UDim2.fromOffset(size, size)
	button.BackgroundColor3 = color
	button.BackgroundTransparency = 0.15
	button.Font = Enum.Font.FredokaOne
	button.TextScaled = true
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Text = text
	button.Visible = false
	button.Parent = gui
	Instance.new("UICorner", button).CornerRadius = UDim.new(1, 0)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.new(1, 1, 1)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.15, 0)
	padding.PaddingRight = UDim.new(0.15, 0)
	padding.Parent = button
	return button
end

local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local scopeButton = roundButton("Scope", UDim2.new(1, -24, 1, -190), 86, Color3.fromRGB(60, 120, 200))
local fireButton = roundButton("FIRE", UDim2.new(1, -120, 1, -110), 96, Color3.fromRGB(215, 70, 60))

local hintToken = 0
local function showHint(text)
	hintToken += 1
	local myToken = hintToken
	hint.Text = text
	task.delay(2, function()
		if hintToken == myToken then
			hint.Text = ""
		end
	end)
end

---------------------------------------------------------------- Scope
local function setScoped(on)
	if on == scoped then
		return
	end
	if on and not equippedRifle then
		return
	end
	scoped = on
	local camera = Workspace.CurrentCamera
	crosshair.Visible = on
	fireButton.Visible = on and isTouch
	scopeButton.Text = on and "Exit" or "Scope"
	TweenService:Create(camera, TweenInfo.new(0.2), { FieldOfView = on and SCOPE_FOV or NORMAL_FOV }):Play()
	UserInputService.MouseDeltaSensitivity = on and 0.4 or 1
	if on then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	else
		player.CameraMode = Enum.CameraMode.Classic
		-- push the camera back out of first person
		player.CameraMinZoomDistance = 12
		task.wait()
		player.CameraMinZoomDistance = 0.5
	end
end

local function updateButtons()
	scopeButton.Visible = equippedRifle ~= nil
	if not equippedRifle then
		task.spawn(setScoped, false)
	end
end

---------------------------------------------------------------- Shooting
local function findAnimalModel(instance)
	while instance and instance ~= Workspace do
		if instance:GetAttribute("AnimalId") then
			return instance
		end
		instance = instance.Parent
	end
	return nil
end

local function drawTracer(fromPosition, toPosition)
	local distance = (toPosition - fromPosition).Magnitude
	local tracer = Instance.new("Part")
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.CanTouch = false
	tracer.Material = Enum.Material.Neon
	tracer.Color = Color3.fromRGB(255, 230, 120)
	tracer.Size = Vector3.new(0.12, 0.12, distance)
	tracer.CFrame = CFrame.lookAt((fromPosition + toPosition) / 2, toPosition)
	tracer.Parent = Workspace
	TweenService:Create(tracer, TweenInfo.new(0.2), { Transparency = 1 }):Play()
	Debris:AddItem(tracer, 0.25)
end

local function shoot()
	local character = player.Character
	if not equippedRifle or not character then
		return
	end
	local rifle = Config.Rifles[player:GetAttribute("RifleLevel") or 1]
	local now = os.clock()
	if now - lastShot < rifle.Cooldown then
		return
	end
	lastShot = now

	-- Aim: centre of the screen when scoped, otherwise where you clicked/tapped
	local camera = Workspace.CurrentCamera
	local ray
	if scoped then
		local viewport = camera.ViewportSize
		ray = camera:ViewportPointToRay(viewport.X / 2, viewport.Y / 2)
	else
		ray = mouse.UnitRay
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local result = Workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
	local hitPosition = result and result.Position or (ray.Origin + ray.Direction * 1000)

	local barrel = equippedRifle:FindFirstChild("Barrel")
	local muzzle = barrel and (barrel.CFrame * CFrame.new(0, 0, -barrel.Size.Z / 2)).Position or ray.Origin
	drawTracer(muzzle, hitPosition)

	if not result then
		return
	end
	local animal = findAnimalModel(result.Instance)
	if not animal then
		return
	end
	local head = character:FindFirstChild("Head")
	if head and (result.Position - head.Position).Magnitude > rifle.Range then
		showHint(("Out of range! Your rifle reaches %d studs."):format(rifle.Range))
		return
	end
	ShootRemote:FireServer(animal:GetAttribute("AnimalId"))
end

---------------------------------------------------------------- Rifle tracking
local function onCharacter(character)
	equippedRifle = nil
	updateButtons()
	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") and child.Name == "Rifle" then
			equippedRifle = child
			if not child:GetAttribute("Hooked") then
				child:SetAttribute("Hooked", true)
				child.Activated:Connect(shoot)
			end
			updateButtons()
		end
	end)
	character.ChildRemoved:Connect(function(child)
		if child == equippedRifle then
			equippedRifle = nil
			updateButtons()
		end
	end)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	onCharacter(player.Character)
end

scopeButton.Activated:Connect(function()
	setScoped(not scoped)
end)
fireButton.Activated:Connect(shoot)

UserInputService.InputBegan:Connect(function(input, processed)
	if input.UserInputType == Enum.UserInputType.MouseButton2 and not processed then
		setScoped(true)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		setScoped(false)
	end
end)

---------------------------------------------------------------- "Needs Lv X" on tags
local animalsFolder = Workspace:WaitForChild("Animals")

local function updateLock(model)
	local tag = model:FindFirstChild("Tag")
	local lock = tag and tag:FindFirstChild("Lock")
	local rarity = Config.RarityByName[model:GetAttribute("Rarity") or ""]
	if not lock or not rarity then
		return
	end
	local level = player:GetAttribute("RifleLevel") or 1
	if rarity.MinRifle > level then
		lock.Text = "Needs Lv " .. rarity.MinRifle .. " rifle"
		lock.Visible = true
	else
		lock.Visible = false
	end
end

animalsFolder.ChildAdded:Connect(function(model)
	if model:WaitForChild("Tag", 5) then
		updateLock(model)
	end
end)
for _, model in ipairs(animalsFolder:GetChildren()) do
	task.spawn(updateLock, model)
end
player:GetAttributeChangedSignal("RifleLevel"):Connect(function()
	for _, model in ipairs(animalsFolder:GetChildren()) do
		updateLock(model)
	end
end)
```

### Test step 4

1. Press Play, then press **1** (or tap the rifle in the hotbar) to equip it.
2. Walk to Bunny Meadow and click a **Common** or **Uncommon** rabbit. It disappears, and Output shows `Collected Common Rabbit ... Bag 1/3`.
3. Shoot a **Rare** or rarer animal: Output shows `Requires Level 2 rifle` and the animal stays. Its tag says "Needs Lv 2 rifle".
4. Collect 3 animals, then try a 4th: "Bag full".
5. Walk back onto the **green pad** in your lodge. Your animals appear on the pedestals and Coins on the leaderboard start going up every second.

If the rifle looks odd in your hand (pointing up or inside your arm), change `tool.Grip = CFrame.new(0, -0.3, 0.4)` in RifleService. It's purely visual.

---

## Step 5: The interface

### `StarterPlayer → StarterPlayerScripts → HUD` (LocalScript)

The coin counter (with income, bag and rifle level), **Shop** and **Collection** buttons, pop-up messages, the **rarity reveal** card (it rolls through the rarities and lands on yours, with a spinning shine for Legendary/Mythic), and a marker pointing to your lodge.

```lua
-- HUD (LocalScript)
-- Location: StarterPlayer > StarterPlayerScripts > HUD
-- Coin counter, bag/rifle status, Shop, Collection, messages, the rarity
-- reveal card and a marker pointing to your lodge. Built entirely from code.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local player = Players.LocalPlayer

local FONT = Enum.Font.FredokaOne
local WHITE = Color3.new(1, 1, 1)
local PANEL = Color3.fromRGB(35, 45, 60)
local GOLD = Color3.fromRGB(255, 205, 60)
local KIND_COLORS = {
	info = Color3.fromRGB(70, 130, 200),
	success = Color3.fromRGB(60, 170, 90),
	warn = Color3.fromRGB(220, 140, 40),
	locked = Color3.fromRGB(200, 60, 80),
}

---------------------------------------------------------------- helpers
local function new(className, props, children)
	local instance = Instance.new(className)
	for key, value in pairs(props or {}) do
		if key ~= "Parent" then
			instance[key] = value
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = instance
	end
	if props and props.Parent then
		instance.Parent = props.Parent
	end
	return instance
end

local function corner(radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius or 12) })
end

local function border(color, thickness)
	return new("UIStroke", { Color = color or WHITE, Thickness = thickness or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local function text(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = FONT
	props.TextScaled = true
	props.TextColor3 = props.TextColor3 or WHITE
	local className = props.ClassName or "TextLabel"
	props.ClassName = nil
	local label = new(className, props)
	new("UITextSizeConstraint", { MaxTextSize = 40, Parent = label })
	return label
end

local function decode(attributeName)
	local raw = player:GetAttribute(attributeName)
	if typeof(raw) ~= "string" then
		return {}
	end
	local ok, value = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return ok and value or {}
end

---------------------------------------------------------------- root
local gui = new("ScreenGui", { Name = "HUD", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })

-- Top bar: coins + status
local topBar = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(300, 74),
	BackgroundColor3 = PANEL, BackgroundTransparency = 0.15, Parent = gui,
}, { corner(16), border(GOLD, 2) })
local coinsLabel = text({ Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 0, 40), TextColor3 = GOLD, Text = "0 coins", Parent = topBar })
local statusLabel = text({ Position = UDim2.fromOffset(10, 44), Size = UDim2.new(1, -20, 0, 24), Text = "", Parent = topBar })

-- Left side menu buttons (big enough for thumbs)
local function menuButton(label, color, y)
	return text({
		ClassName = "TextButton", Text = label, AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, y), Size = UDim2.fromOffset(110, 56),
		BackgroundTransparency = 0.1, BackgroundColor3 = color, Parent = gui,
	})
end
local shopButton = menuButton("Shop", Color3.fromRGB(60, 170, 90), -34)
local collectionButton = menuButton("Collection", Color3.fromRGB(70, 130, 200), 34)
for _, button in ipairs({ shopButton, collectionButton }) do
	corner(14).Parent = button
	border(WHITE, 2).Parent = button
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), Parent = button })
end

---------------------------------------------------------------- panels
local function makePanel(title)
	local panel = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromScale(0.7, 0.75),
		BackgroundColor3 = PANEL, Visible = false, ZIndex = 5, Parent = gui,
	}, { corner(18), border(WHITE, 3), new("UISizeConstraint", { MaxSize = Vector2.new(560, 440) }) })
	text({ Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -80, 0, 38), Text = title, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5, Parent = panel })
	local close = text({
		ClassName = "TextButton", Text = "X", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8),
		Size = UDim2.fromOffset(40, 40), BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(200, 60, 70), ZIndex = 6, Parent = panel,
	})
	corner(10).Parent = close
	close.Activated:Connect(function()
		panel.Visible = false
	end)
	local list = new("ScrollingFrame", {
		Position = UDim2.fromOffset(12, 56), Size = UDim2.new(1, -24, 1, -68), BackgroundTransparency = 1,
		ScrollBarThickness = 8, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 5, Parent = panel,
	}, { new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	return panel, list
end

local shopPanel, shopList = makePanel("Rifle Shop")
local collectionPanel, collectionList = makePanel("Collection")

local function clearList(list)
	for _, child in ipairs(list:GetChildren()) do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

local function row(list, height, order, color)
	return new("Frame", {
		Size = UDim2.new(1, -10, 0, height), BackgroundColor3 = color or Color3.fromRGB(55, 65, 85), LayoutOrder = order, ZIndex = 5, Parent = list,
	}, { corner(12) })
end

---------------------------------------------------------------- toasts
local toastHolder = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 88), Size = UDim2.fromOffset(440, 200), BackgroundTransparency = 1, Parent = gui,
}, { new("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }) })
local toastCount = 0

local function toast(message, kind)
	toastCount += 1
	local frame = new("Frame", {
		Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = KIND_COLORS[kind] or KIND_COLORS.info, BackgroundTransparency = 0.1,
		LayoutOrder = toastCount, Parent = toastHolder,
	}, { corner(10) })
	local label = text({ Position = UDim2.fromOffset(10, 3), Size = UDim2.new(1, -20, 1, -6), Text = message, Parent = frame })
	-- keep at most 4 messages
	local toasts = {}
	for _, child in ipairs(toastHolder:GetChildren()) do
		if child:IsA("Frame") then
			table.insert(toasts, child)
		end
	end
	table.sort(toasts, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for index = 1, #toasts - 4 do
		toasts[index]:Destroy()
	end
	task.delay(3.5, function()
		if frame.Parent then
			TweenService:Create(frame, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(label, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
			task.wait(0.3)
			frame:Destroy()
		end
	end)
end

---------------------------------------------------------------- status + shop + collection
local function refreshStatus()
	local carried = decode("Carried")
	local level = player:GetAttribute("RifleLevel") or 1
	coinsLabel.Text = Config.formatNumber(player:GetAttribute("Coins") or 0) .. " coins"
	statusLabel.Text = ("+%s/s   |   Bag %d/%d   |   Rifle Lv %d"):format(
		Config.formatNumber(player:GetAttribute("Income") or 0), #carried, Config.CarryLimit, level)
end

local function refreshShop()
	clearList(shopList)
	local coins = player:GetAttribute("Coins") or 0
	local level = player:GetAttribute("RifleLevel") or 1
	for _, rifle in ipairs(Config.Rifles) do
		local frame = row(shopList, 70, rifle.Level)
		new("Frame", { Size = UDim2.new(0, 8, 1, 0), BackgroundColor3 = rifle.Color, ZIndex = 5, Parent = frame }, { corner(4) })
		text({ Position = UDim2.fromOffset(18, 6), Size = UDim2.new(0.6, -18, 0, 30), Text = ("Lv %d  %s"):format(rifle.Level, rifle.Name), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5, Parent = frame })
		text({ Position = UDim2.fromOffset(18, 38), Size = UDim2.new(0.6, -18, 0, 24), Text = ("Collects: %s  |  Range %d"):format(Config.unlockText(rifle.Level), rifle.Range), TextColor3 = Color3.fromRGB(200, 210, 230), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5, Parent = frame })

		local label, color = "", Color3.fromRGB(110, 110, 120)
		if rifle.Level <= level then
			label = "Owned"
		elseif rifle.Level == level + 1 then
			label = Config.formatNumber(rifle.Price) .. " coins"
			color = coins >= rifle.Price and Color3.fromRGB(60, 170, 90) or Color3.fromRGB(150, 110, 60)
		else
			label = "Locked"
		end
		local buy = text({
			ClassName = "TextButton", Text = label, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.new(0.36, 0, 0, 48), BackgroundTransparency = 0, BackgroundColor3 = color, ZIndex = 6, Parent = frame,
		})
		corner(10).Parent = buy
		new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), Parent = buy })
		if rifle.Level == level + 1 then
			buy.Activated:Connect(function()
				local ok, message = Remotes.BuyRifle:InvokeServer(rifle.Level)
				toast(message, ok and "success" or "warn")
			end)
		end
	end
end

local function animalRow(list, record, order)
	local rarity = Config.RarityByName[record.Rarity] or Config.Rarities[1]
	local frame = row(list, 56, order)
	new("Frame", { Size = UDim2.new(0, 8, 1, 0), BackgroundColor3 = rarity.Color, ZIndex = 5, Parent = frame }, { corner(4) })
	text({ Position = UDim2.fromOffset(18, 4), Size = UDim2.new(1, -28, 0, 26), Text = record.Rarity .. " " .. record.Species, TextColor3 = rarity.Color, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5, Parent = frame })
	text({ Position = UDim2.fromOffset(18, 30), Size = UDim2.new(1, -28, 0, 20), TextColor3 = Color3.fromRGB(210, 215, 230), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5, Parent = frame,
		Text = ("Size %.2fx  |  %s kg  |  +%s/s"):format(record.Size, tostring(record.Weight), Config.formatNumber(record.Income)) })
end

local function header(list, label, order)
	text({ Size = UDim2.new(1, -10, 0, 28), Text = label, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, ZIndex = 5, Parent = list })
end

local function refreshCollection()
	clearList(collectionList)
	local displayed = decode("Displayed")
	local carried = decode("Carried")
	local discovered = decode("Discovered")
	local order = 0
	local function nextOrder()
		order += 1
		return order
	end

	header(collectionList, ("On display (%d/%d)  +%s/s"):format(#displayed, Config.DisplaySlots, Config.formatNumber(player:GetAttribute("Income") or 0)), nextOrder())
	if #displayed == 0 then
		text({ Size = UDim2.new(1, -10, 0, 24), Text = "Nothing yet. Collect animals and bring them home!", TextColor3 = Color3.fromRGB(180, 185, 200), LayoutOrder = nextOrder(), ZIndex = 5, Parent = collectionList })
	end
	for _, record in ipairs(displayed) do
		animalRow(collectionList, record, nextOrder())
	end

	if #carried > 0 then
		header(collectionList, ("In your bag (%d/%d), drop them off at your lodge"):format(#carried, Config.CarryLimit), nextOrder())
		for _, record in ipairs(carried) do
			animalRow(collectionList, record, nextOrder())
		end
	end

	-- Index: which species/rarity combos you've found
	local found = 0
	for _ in pairs(discovered) do
		found += 1
	end
	header(collectionList, ("Animal Index (%d/%d)"):format(found, #Config.SpeciesOrder * #Config.Rarities), nextOrder())
	for _, speciesName in ipairs(Config.SpeciesOrder) do
		local frame = row(collectionList, 40, nextOrder())
		text({ Position = UDim2.fromOffset(10, 6), Size = UDim2.new(0.25, -10, 1, -12), Text = speciesName, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5, Parent = frame })
		for index, rarity in ipairs(Config.Rarities) do
			local has = discovered[speciesName .. "_" .. rarity.Name] == true
			local cell = text({
				Position = UDim2.new(0.25 + (index - 1) * 0.125, 2, 0, 6), Size = UDim2.new(0.125, -4, 1, -12),
				BackgroundTransparency = 0, BackgroundColor3 = has and rarity.Color or Color3.fromRGB(40, 45, 55),
				Text = has and rarity.Name:sub(1, 1) or "?", TextColor3 = has and Color3.fromRGB(20, 20, 20) or Color3.fromRGB(120, 125, 140),
				ZIndex = 5, Parent = frame,
			})
			corner(6).Parent = cell
		end
	end
end

local function openPanel(panel, refresh)
	local wasOpen = panel.Visible
	shopPanel.Visible = false
	collectionPanel.Visible = false
	if not wasOpen then
		refresh()
		panel.Visible = true
	end
end
shopButton.Activated:Connect(function()
	openPanel(shopPanel, refreshShop)
end)
collectionButton.Activated:Connect(function()
	openPanel(collectionPanel, refreshCollection)
end)

local function onDataChanged()
	refreshStatus()
	if shopPanel.Visible then
		refreshShop()
	end
	if collectionPanel.Visible then
		refreshCollection()
	end
end
for _, attributeName in ipairs({ "RifleLevel", "Carried", "Displayed", "Discovered", "Income" }) do
	player:GetAttributeChangedSignal(attributeName):Connect(onDataChanged)
end
-- Coins change every second: only redraw the shop buttons when it matters
local lastCoins = 0
player:GetAttributeChangedSignal("Coins"):Connect(function()
	refreshStatus()
	local coins = player:GetAttribute("Coins") or 0
	local level = player:GetAttribute("RifleLevel") or 1
	local nextRifle = Config.Rifles[level + 1]
	if shopPanel.Visible and nextRifle and (lastCoins >= nextRifle.Price) ~= (coins >= nextRifle.Price) then
		refreshShop()
	end
	lastCoins = coins
end)
refreshStatus()

---------------------------------------------------------------- rarity reveal
local revealQueue = {}
local revealing = false

local overlay = new("TextButton", {
	Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Text = "",
	AutoButtonColor = false, Visible = false, ZIndex = 20, Parent = gui,
})
local card = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(300, 300),
	BackgroundColor3 = PANEL, ZIndex = 21, Parent = overlay,
}, { corner(22) })
local cardStroke = border(WHITE, 5)
cardStroke.Parent = card
local cardScale = new("UIScale", { Scale = 0, Parent = card })
local shine = new("UIGradient", {
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(120, 120, 120)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
	}),
	Enabled = false, Parent = cardStroke,
})
local newBadge = text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(120, 34), BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(255, 80, 80), Text = "NEW!", ZIndex = 23, Parent = card })
corner(10).Parent = newBadge
local rarityText = text({ Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -24, 0, 56), Text = "", ZIndex = 22, Parent = card })
local speciesText = text({ Position = UDim2.fromOffset(12, 88), Size = UDim2.new(1, -24, 0, 40), Text = "", ZIndex = 22, Parent = card })
local statsText = text({ Position = UDim2.fromOffset(20, 140), Size = UDim2.new(1, -40, 0, 100), Text = "", TextColor3 = Color3.fromRGB(220, 225, 235), ZIndex = 22, Parent = card })
local tapText = text({ Position = UDim2.new(0, 12, 1, -44), Size = UDim2.new(1, -24, 0, 26), Text = "Tap to continue", TextColor3 = Color3.fromRGB(160, 165, 180), ZIndex = 22, Parent = card })

local closeToken = 0
local function closeReveal()
	if not overlay.Visible then
		return
	end
	closeToken += 1
	TweenService:Create(cardScale, TweenInfo.new(0.15), { Scale = 0 }):Play()
	TweenService:Create(overlay, TweenInfo.new(0.15), { BackgroundTransparency = 1 }):Play()
	task.wait(0.15)
	overlay.Visible = false
	shine.Enabled = false
	revealing = false
end
overlay.Activated:Connect(function()
	if tapText.Visible then -- ignore taps while the rarity is still rolling
		closeReveal()
	end
end)

local function showReveal(record, isNew)
	revealing = true
	local rarity = Config.RarityByName[record.Rarity] or Config.Rarities[1]
	overlay.Visible = true
	newBadge.Visible = false
	speciesText.Text = record.Species
	statsText.Text = ""
	tapText.Visible = false
	cardStroke.Color = WHITE
	TweenService:Create(overlay, TweenInfo.new(0.2), { BackgroundTransparency = 0.5 }):Play()
	TweenService:Create(cardScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	-- Slot-machine roll through the rarities, slowing down, landing on the real one
	local delayTime = 0.04
	local steps = 10 + rarity.Order
	for step = 1, steps do
		local shown = Config.Rarities[((step - 1) % #Config.Rarities) + 1]
		if step == steps then
			shown = rarity
		end
		rarityText.Text = shown.Name
		rarityText.TextColor3 = shown.Color
		task.wait(delayTime)
		delayTime *= 1.18
	end

	-- Land!
	cardStroke.Color = rarity.Color
	newBadge.Visible = isNew
	statsText.Text = ("Size: %.2fx\nWeight: %s kg\nValue: +%s coins/s"):format(record.Size, tostring(record.Weight), Config.formatNumber(record.Income))
	tapText.Visible = true
	cardScale.Scale = 1.15
	TweenService:Create(cardScale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	if rarity.Order >= 5 then -- Legendary / Mythic: spinning shine on the border
		shine.Enabled = true
		shine.Rotation = 0
		TweenService:Create(shine, TweenInfo.new(2.5, Enum.EasingStyle.Linear), { Rotation = 720 }):Play()
	end

	closeToken += 1
	local myToken = closeToken
	task.delay(rarity.Order >= 5 and 4 or 2.5, function()
		if closeToken == myToken then
			closeReveal()
		end
	end)
end

Remotes:WaitForChild("Reveal").OnClientEvent:Connect(function(record, isNew)
	table.insert(revealQueue, { record, isNew })
	if revealing then
		return
	end
	while #revealQueue > 0 do
		local item = table.remove(revealQueue, 1)
		showReveal(item[1], item[2])
		while revealing do
			task.wait(0.1)
		end
	end
end)

Remotes:WaitForChild("Notify").OnClientEvent:Connect(toast)

---------------------------------------------------------------- marker to your lodge
task.spawn(function()
	local bases = Workspace:WaitForChild("Bases")
	local base = bases:WaitForChild("Base_" .. player.UserId)
	local pad = base:WaitForChild("DepositPad")
	local marker = new("BillboardGui", {
		Name = "HomeMarker", Adornee = pad, Size = UDim2.fromOffset(190, 36), StudsOffsetWorldSpace = Vector3.new(0, 7, 0),
		AlwaysOnTop = true, LightInfluence = 0, ResetOnSpawn = false, Parent = player.PlayerGui,
	})
	local label = text({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.2, BackgroundColor3 = Color3.fromRGB(60, 170, 90), Text = "", Parent = marker })
	corner(10).Parent = label
	while marker.Parent and pad.Parent do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local carriedCount = #decode("Carried")
		if root then
			local distance = math.floor((root.Position - pad.Position).Magnitude)
			marker.Enabled = distance > 25
			label.Text = carriedCount > 0 and ("Drop off here (%d studs)"):format(distance) or ("Your lodge (%d studs)"):format(distance)
			label.BackgroundColor3 = carriedCount >= Config.CarryLimit and Color3.fromRGB(220, 140, 40) or Color3.fromRGB(60, 170, 90)
		end
		task.wait(0.3)
	end
end)
```

### Test step 5: the full loop

1. Coins, `+X/s`, `Bag 0/3` and `Rifle Lv 1` are shown at the top.
2. Shoot a rabbit: the reveal card rolls through the rarities, then shows size, weight and value. Tap to close it early.
3. The green **"Drop off here"** marker points home and turns orange when your bag is full.
4. Drop off, wait for coins, open **Shop** and buy the **Ranger Rifle** (300). Rare tags lose their lock, and you can now collect Rares.
5. **Collection** shows your display, your bag and an index of all 30 species/rarity combos.

---

## Step 6: Playtest checklist

- **Mobile:** in the **Test** tab, use the **Device** emulator (choose a phone, landscape). Check that buttons are tappable, Scope + FIRE work, and panels fit.
- **Two players:** Test tab → **Clients and Servers** → 2 players → Start. Each player gets their own lodge. Both try to shoot the same animal: only one gets it.
- **Saving** (needs Step 0.4): earn coins, Stop, Play again. Your coins, rifle and displayed animals should come back.
- **Fast progression test:** set `Config.StartingCoins = 100000` in GameConfig to try the shop quickly. This only applies to new saves, so it works every time if saving is off. Set it back to `0` afterwards!

## Tuning cheat sheet (all in GameConfig)

| Want to change | Edit |
|---|---|
| How rare each rarity is | `Weight` in `Config.Rarities` |
| How much animals earn | `BaseIncome` (species) and `Multiplier` (rarity) |
| Upgrade prices and range | `Config.Rifles` |
| How many animals per zone, zone size and position | `Config.Zones` |
| Bag size, base slots, respawn time | `CarryLimit`, `DisplaySlots`, `RespawnTime` |
| How far away you can see tags | `LabelDistance` |

## Troubleshooting

- **Nothing happens / red error in Output:** almost always a misspelled object name or wrong location. Compare with the folder tree above.
- **"Infinite yield possible on ... Remotes":** you added RifleClient or HUD before Step 3.
- **Shots never hit:** make sure the rifle is equipped and you're within range (160 studs at Level 1). A tree trunk or rock between you and the animal blocks the shot ("No clear shot!").
- **Doesn't save:** publish the place and enable API access (Step 0.4). Studio saves go to the real save data of that place.

## Ideas for the next version

Sounds and hit effects, offline earnings, a sell button in Collection, switching save data to ProfileStore (safer when players join a new server quickly), more biomes with new species, vehicles, trading and competitions.
