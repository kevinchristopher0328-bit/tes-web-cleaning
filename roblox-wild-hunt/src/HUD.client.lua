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
