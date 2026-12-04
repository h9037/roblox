--!strict
-- Egg stands along the back of the launch pen. Walk up to one and press E
-- (or tap it on a phone) to open the egg shop on that egg.
-- The client listens for these prompts; the server only builds them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Pets = require(ReplicatedStorage.Shared.Pets)
local Theme = Config.Theme

local EggStands = {}

local function short(n: number): string
	local units = { "", "K", "M", "B", "T" }
	local i = 1
	while n >= 1000 and i < #units do
		n /= 1000
		i += 1
	end
	local text = if n < 10 and i > 1 then ("%.1f"):format(n) else tostring(math.floor(n))
	return (text:gsub("%.0$", "")) .. units[i]
end

function EggStands.Build()
	local folder = Instance.new("Model")
	folder.Name = "EggStands"
	folder.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local count = #Pets.Eggs
	local spacing = 9
	for i, egg in Pets.Eggs do
		local x = (i - (count + 1) / 2) * spacing
		local base = Vector3.new(x, 0, 33.5)

		local pedestal = Instance.new("Part")
		pedestal.Name = egg.Id .. "Stand"
		pedestal.Anchored = true
		pedestal.Shape = Enum.PartType.Cylinder
		pedestal.Size = Vector3.new(2.4, 5, 5)
		pedestal.CFrame = CFrame.new(base + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
		pedestal.Color = Theme.White
		pedestal.Material = Enum.Material.SmoothPlastic
		pedestal.Parent = folder

		local ring = Instance.new("Part")
		ring.Name = "Ring"
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.5, 5.4, 5.4)
		ring.CFrame = CFrame.new(base + Vector3.new(0, 2.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
		ring.Color = egg.Spots
		ring.Material = Enum.Material.Neon
		ring.Parent = folder

		local model = Pets.BuildEgg(egg)
		model.Name = egg.Id .. "Egg"
		Pets.Place(model, CFrame.new(base + Vector3.new(0, 4.5, 0)))
		model.Parent = folder

		-- Name and price floating above the egg.
		local sign = Instance.new("BillboardGui")
		sign.Size = UDim2.fromOffset(200, 70)
		sign.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
		sign.MaxDistance = 80
		sign.Parent = model.PrimaryPart
		local function text(t: string, y: number, h: number, color: Color3)
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Position = UDim2.fromScale(0, y)
			l.Size = UDim2.fromScale(1, h)
			l.Font = Enum.Font.FredokaOne
			l.TextScaled = true
			l.TextColor3 = color
			l.Text = t
			local s = Instance.new("UIStroke")
			s.Thickness = 2.5
			s.Parent = l
			l.Parent = sign
		end
		text(egg.Name, 0, 0.55, Theme.White)
		text("$" .. short(egg.Price), 0.55, 0.45, Theme.Yellow)

		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "EggPrompt"
		prompt.ActionText = "Hatch"
		prompt.ObjectText = egg.Name
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("EggId", egg.Id)
		prompt.Parent = pedestal
	end

	folder.Parent = Workspace
end

return EggStands
