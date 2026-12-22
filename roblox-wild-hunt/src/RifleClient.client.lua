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
