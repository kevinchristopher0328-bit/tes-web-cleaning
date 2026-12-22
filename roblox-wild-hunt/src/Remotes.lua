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
