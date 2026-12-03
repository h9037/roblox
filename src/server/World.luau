--!strict
-- Builds a simple throwing field when the game starts, so the game is
-- playable before any map is built by hand. Once you build your own map in
-- Studio, put a Model named "ThrowField" in Workspace and this is skipped.

local Workspace = game:GetService("Workspace")

local World = {}

local SEGMENT_LENGTH = 2000 -- parts can be at most 2048 studs long
local SEGMENTS = 4
local WIDTH = 240
local MARKER_EVERY = 100

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function sign(text: string, position: Vector3, parent: Instance)
	local post = part({
		Name = "Marker",
		Size = Vector3.new(8, 6, 1),
		Position = position + Vector3.new(0, 3, 0),
		Color = Color3.fromRGB(250, 250, 245),
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.CanvasSize = Vector2.new(160, 120)
	gui.Parent = post
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = Color3.fromRGB(30, 40, 50)
	label.Parent = gui
end

function World.Build()
	if Workspace:FindFirstChild("ThrowField") then
		return
	end

	-- The default Baseplate would overlap our ground, so hide it while playing.
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end

	local field = Instance.new("Model")
	field.Name = "ThrowField"

	-- Grass strips running away from the spawn along -Z.
	for i = 0, SEGMENTS - 1 do
		part({
			Name = "Ground",
			Size = Vector3.new(WIDTH, 4, SEGMENT_LENGTH),
			Position = Vector3.new(0, -2, -(i * SEGMENT_LENGTH) - SEGMENT_LENGTH / 2 + 60),
			Color = if i % 2 == 0 then Color3.fromRGB(90, 170, 80) else Color3.fromRGB(82, 160, 74),
			Material = Enum.Material.Grass,
			Parent = field,
		})
	end

	-- A white line and a sign every 100 studs so players see how far they threw.
	local total = SEGMENTS * SEGMENT_LENGTH - 100
	for z = MARKER_EVERY, total, MARKER_EVERY do
		part({
			Name = "Line",
			Size = Vector3.new(WIDTH, 0.2, 1),
			Position = Vector3.new(0, 0.1, -z),
			Color = Color3.new(1, 1, 1),
			CanCollide = false,
			CanQuery = false,
			Parent = field,
		})
		sign(tostring(z), Vector3.new(-WIDTH / 2 + 12, 0, -z), field)
		sign(tostring(z), Vector3.new(WIDTH / 2 - 12, 0, -z), field)
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "ThrowSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.lookAt(Vector3.new(0, 0.5, 20), Vector3.new(0, 0.5, -100))
	spawn.Color = Color3.fromRGB(240, 200, 60)
	spawn.Duration = 0
	spawn.Parent = field

	field.Parent = Workspace
end

return World
