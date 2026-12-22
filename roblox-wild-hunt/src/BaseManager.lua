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
