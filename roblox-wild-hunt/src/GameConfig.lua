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
-- ModelLength = length in studs of the imported 3D model at size 1.0.
Config.Species = {
	Rabbit = { BaseIncome = 1, BaseWeight = 2,   Speed = 9, ModelLength = 3.4 },
	Fox    = { BaseIncome = 2, BaseWeight = 7,   Speed = 11, ModelLength = 5.5 },
	Deer   = { BaseIncome = 3, BaseWeight = 70,  Speed = 10, ModelLength = 5.6 },
	Boar   = { BaseIncome = 4, BaseWeight = 90,  Speed = 7, ModelLength = 5.4 },
	Bear   = { BaseIncome = 6, BaseWeight = 300, Speed = 5, ModelLength = 6.8 },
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
-- ModelLength = length in studs of the imported 3D model. Grip = where the hand holds it, as a
-- fraction of the model's size from its centre (Y: up is positive, Z: towards the stock is positive).
-- MuzzleY = height of the barrel, as the same kind of fraction (the bullet trail starts there).
Config.Rifles = {
	{ Level = 1, Name = "Rusty Rifle",  Price = 0,      Range = 160, Cooldown = 1.0, Color = Color3.fromRGB(120, 120, 120), ModelLength = 4.6, Grip = Vector3.new(0, -0.1, 0.2), MuzzleY = 0.12 },
	{ Level = 2, Name = "Ranger Rifle", Price = 300,    Range = 200, Cooldown = 0.9, Color = Color3.fromRGB(70, 155, 255), ModelLength = 4.8, Grip = Vector3.new(0, -0.1, 0.2), MuzzleY = 0.12 },
	{ Level = 3, Name = "Hunter Rifle", Price = 3000,   Range = 240, Cooldown = 0.8, Color = Color3.fromRGB(185, 95, 255), ModelLength = 5, Grip = Vector3.new(0, -0.1, 0.2), MuzzleY = 0.12 },
	{ Level = 4, Name = "Golden Rifle", Price = 30000,  Range = 280, Cooldown = 0.7, Color = Color3.fromRGB(255, 190, 40), ModelLength = 5.2, Grip = Vector3.new(0, -0.1, 0.2), MuzzleY = 0.12 },
	{ Level = 5, Name = "Mythic Rifle", Price = 250000, Range = 320, Cooldown = 0.6, Color = Color3.fromRGB(255, 60, 125), ModelLength = 5.4, Grip = Vector3.new(0, -0.1, 0.2), MuzzleY = 0.12 },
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
