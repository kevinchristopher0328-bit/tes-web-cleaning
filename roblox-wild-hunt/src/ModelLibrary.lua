-- ModelLibrary (ModuleScript)
-- Location: ServerScriptService > Server > ModelLibrary
-- Finds the 3D models you imported from WildHunt_Models.glb and gets them ready
-- to use: correct size, correct direction, no collisions.
-- If a model is missing the game keeps using the old blocky version of it, so
-- nothing breaks before (or without) the import.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local ModelLibrary = {}

local templates = nil -- [name] = { Part = MeshPart, Turn = CFrame }

local function wantedNames()
	local wanted = {}
	for _, species in ipairs(Config.SpeciesOrder) do
		wanted[species] = true
	end
	for _, rifle in ipairs(Config.Rifles) do
		wanted["Rifle" .. rifle.Level] = true
	end
	return wanted
end

-- In WildHunt_Models.glb each animal stands straight in front of the rifle with
-- the same number (Rabbit in front of Rifle1, Fox in front of Rifle2, ...), and
-- everything faces the same way. So "rifle -> animal" is the forward direction,
-- even if the importer or you turned the whole model around.
local function findForward(parts)
	for index, species in ipairs(Config.SpeciesOrder) do
		local animal, rifle = parts[species], parts["Rifle" .. index]
		if animal and rifle then
			local delta = animal.Position - rifle.Position
			local flat = Vector3.new(delta.X, 0, delta.Z)
			if flat.Magnitude > 0.01 then
				return flat.Unit
			end
		end
	end
	return Vector3.new(0, 0, -1)
end

local function load()
	templates = {}
	local wanted = wantedNames()
	local parts = {}
	for _, place in ipairs({ ServerStorage, ReplicatedStorage, Workspace }) do
		for _, item in ipairs(place:GetDescendants()) do
			if item:IsA("MeshPart") and wanted[item.Name] and not parts[item.Name] then
				parts[item.Name] = item
			end
		end
	end

	local forward = findForward(parts)
	local undoTurn = CFrame.lookAt(Vector3.zero, forward):Inverse()

	local found, missing = 0, {}
	local folder = Instance.new("Folder")
	folder.Name = "ModelTemplates"
	folder.Parent = ServerStorage
	for name in pairs(wanted) do
		local part = parts[name]
		if part then
			found += 1
			templates[name] = { Part = part, Turn = undoTurn * part.CFrame.Rotation }
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false -- shots hit the simple HitBox instead (faster)
			part.Massless = true
			part.Parent = folder -- also takes it out of the Workspace
		else
			table.insert(missing, name)
		end
	end

	if found == 0 then
		warn("[ModelLibrary] No imported 3D models found, using the blocky ones. Import WildHunt_Models.glb to upgrade.")
	elseif #missing > 0 then
		table.sort(missing)
		warn("[ModelLibrary] Missing 3D models (using blocky ones): " .. table.concat(missing, ", "))
	else
		print("[ModelLibrary] All " .. found .. " 3D models loaded")
	end
end

-- Returns a ready MeshPart plus its rotation, or nil if it wasn't imported.
-- The model is resized so it is `length` studs long from front to back.
-- Returns: part, turn (put it at position * turn to make it face -Z), size (as seen facing -Z)
function ModelLibrary.get(name, length)
	if not templates then
		load()
	end
	local template = templates[name]
	if not template then
		return nil
	end
	local part = template.Part:Clone()
	local turn = template.Turn
	-- Work out how big the mesh is along each world axis once it faces -Z
	local function facingSize()
		local x, y, z = turn.XVector * part.Size.X, turn.YVector * part.Size.Y, turn.ZVector * part.Size.Z
		return Vector3.new(
			math.abs(x.X) + math.abs(y.X) + math.abs(z.X),
			math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y),
			math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
		)
	end
	part.Size *= length / facingSize().Z
	return part, turn, facingSize()
end

return ModelLibrary
