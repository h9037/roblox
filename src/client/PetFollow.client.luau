--!strict
-- Draws every player's equipped pets, floating along behind them.
-- The server lists each player's pets in a "Pets" attribute ("Puppy,Kitty");
-- each client builds the models locally, so it costs the server nothing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Pets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pets"))

local folder = Instance.new("Folder")
folder.Name = "ClientPets"
folder.Parent = Workspace

type Entry = { Models: { Model }, Frames: { CFrame }, Connection: RBXScriptConnection? }
local entries: { [Player]: Entry } = {}

local function clear(player: Player)
	local entry = entries[player]
	if entry then
		for _, m in entry.Models do
			m:Destroy()
		end
		entry.Models = {}
		entry.Frames = {}
	end
end

local function rebuild(player: Player)
	clear(player)
	local entry = entries[player]
	if not entry then
		return
	end
	local list = player:GetAttribute("Pets")
	if type(list) ~= "string" then
		return
	end
	for id in string.gmatch(list, "[^,]+") do
		local def = Pets.Get(id)
		if def then
			local model = Pets.BuildModel(def)
			model.Parent = folder
			table.insert(entry.Models, model)
		end
	end
end

local function watch(player: Player)
	entries[player] = { Models = {}, Frames = {}, Connection = nil }
	entries[player].Connection = player:GetAttributeChangedSignal("Pets"):Connect(function()
		rebuild(player)
	end)
	rebuild(player)
end

Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	watch(p)
end
Players.PlayerRemoving:Connect(function(player)
	clear(player)
	local entry = entries[player]
	if entry and entry.Connection then
		entry.Connection:Disconnect()
	end
	entries[player] = nil
end)

local HIDDEN = CFrame.new(0, -1000, 0)

RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	local smooth = math.clamp(dt * 8, 0, 1)
	for player, entry in entries do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local count = #entry.Models
		for i, model in entry.Models do
			if not root then
				Pets.Place(model, HIDDEN)
				entry.Frames[i] = nil
				continue
			end
			-- Spread the pets in an arc behind the player.
			local angle = (i - (count + 1) / 2) * 0.75
			local offset = Vector3.new(math.sin(angle) * 6, 0, math.cos(angle) * 6)
			local pos = root.CFrame:PointToWorldSpace(offset)
			local bob = math.sin(t * 3 + i * 1.3) * 0.5
			pos = Vector3.new(pos.X, root.Position.Y - 1.2 + bob, pos.Z)
			local look = root.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude < 0.01 then
				flat = Vector3.new(0, 0, -1)
			end
			local target = CFrame.lookAt(pos, pos + flat.Unit)
			local current = entry.Frames[i]
			-- Snap if it's far away (just spawned or teleported), else glide.
			if not current or (current.Position - pos).Magnitude > 60 then
				current = target
			else
				current = current:Lerp(target, smooth)
			end
			entry.Frames[i] = current
			-- A little hop as they float along.
			Pets.Place(model, current * CFrame.Angles(0, 0, math.sin(t * 6 + i) * 0.08))
		end
	end
end)
