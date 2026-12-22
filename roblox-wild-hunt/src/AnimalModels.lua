-- AnimalModels (ModuleScript)
-- Location: ServerScriptService > Server > AnimalModels
-- Builds the animals. Uses the imported 3D models when they exist (see ModelLibrary),
-- otherwise blocky low-poly animals made of Parts.
-- Each animal faces -Z (its head is at the front).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local ModelLibrary = require(script.Parent:WaitForChild("ModelLibrary"))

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

-- Builds the animal from an imported 3D model. "Body" and "Head" stay as invisible
-- parts, because the other scripts move the Body and hang name tags on the Head.
-- Returns nil if that model wasn't imported.
local function buildFromMesh(model, speciesName, rarity)
	local mesh, turn, size = ModelLibrary.get(speciesName, Config.Species[speciesName].ModelLength)
	if not mesh then
		return nil
	end
	local bodyY = size.Y / 2
	local bodyCFrame = CFrame.new(0, bodyY, 0)
	local body = addPart(model, "Body", Vector3.new(1, 1, 1), bodyCFrame, Color3.new(1, 1, 1))
	body.Transparency = 1
	body.CastShadow = false
	local head = addPart(model, "Head", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, size.Y - 0.25, -size.Z * 0.35), Color3.new(1, 1, 1))
	head.Transparency = 1
	head.CastShadow = false

	mesh.Name = "Mesh"
	mesh.CFrame = bodyCFrame * turn
	mesh.Parent = model

	-- Legendary and Mythic animals get tinted and outlined with their rarity colour
	if rarity.Order >= 5 then
		local highlight = Instance.new("Highlight")
		highlight.FillColor = rarity.Color
		highlight.FillTransparency = rarity.Order >= 6 and 0.4 or 0.6
		highlight.OutlineColor = rarity.Color
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded -- not visible through trees
		highlight.Adornee = mesh
		highlight.Parent = model
	end
	return body, bodyY
end

-- Builds the blocky version. Returns: body, height of its centre above the ground.
local function buildFromParts(model, spec, rarity)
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

	return body, bodyY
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

	local body, bodyY = buildFromMesh(model, speciesName, rarity)
	local isMesh = body ~= nil
	if not isMesh then
		body, bodyY = buildFromParts(model, spec, rarity)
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
	if rarity.Order >= 6 and not isMesh then -- Mythic: glowing body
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
