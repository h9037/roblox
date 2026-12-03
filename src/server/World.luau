--!strict
-- Builds a bright, colorful throwing field and sets up lighting when the
-- game starts, so the game looks good before any map is built by hand.
-- Once you build your own map in Studio, put a Model named "ThrowField" in
-- Workspace and the field part of this is skipped (lighting still applies
-- unless Lighting already has a ColorCorrection effect in it).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local World = {}

local FIELD_LENGTH = 8000
local MAX_PART = 2000 -- parts can be at most 2048 studs long
local WIDTH = 240
local MARKER_EVERY = 100
local START_Z = 40 -- the field starts a little behind the spawn

local rng = Random.new(7)

local function part(props: { [string]: any }): BasePart
	local className = props.ClassName or "Part"
	local p = Instance.new(className) :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		if k ~= "ClassName" then
			(p :: any)[k] = v
		end
	end
	return p
end

-- Decorations should never stop a throw mid-air, so they can't be touched.
local function decor(props: { [string]: any }): BasePart
	props.CanCollide = false
	props.CanTouch = false
	props.CanQuery = false
	return part(props)
end

local function zoneAt(distance: number)
	local current = Config.Zones[1]
	for _, zone in Config.Zones do
		if distance >= zone.From then
			current = zone
		end
	end
	return current
end

local function label(parent: Instance, text: string, color: Color3, size: Vector2, offset: Vector3)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(size.X, size.Y)
	gui.StudsOffset = offset
	gui.LightInfluence = 0
	gui.MaxDistance = 1200
	gui.Parent = parent
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = color
	t.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = Config.Theme.Ink
	stroke.Parent = t
end

local function buildGround(field: Model)
	-- One stretch of ground per zone, split so no part is too long.
	for i, zone in Config.Zones do
		local from = zone.From
		local to = if Config.Zones[i + 1] then Config.Zones[i + 1].From else FIELD_LENGTH
		if from >= FIELD_LENGTH then
			break
		end
		to = math.min(to, FIELD_LENGTH)
		if i == 1 then
			from = -START_Z
		end
		local z = from
		while z < to do
			local len = math.min(MAX_PART, to - z)
			part({
				Name = "Ground",
				Size = Vector3.new(WIDTH, 4, len),
				Position = Vector3.new(0, -2, -(z + len / 2)),
				Color = zone.Color:Lerp(Color3.fromRGB(90, 190, 90), 0.55),
				Material = Enum.Material.Grass,
				Parent = field,
			})
			z += len
		end
		-- A big arch announces each new zone.
		if zone.From > 0 then
			for _, side in { -1, 1 } do
				decor({
					Name = "ArchPillar",
					Size = Vector3.new(6, 40, 6),
					Position = Vector3.new(side * (WIDTH / 2 - 6), 20, -zone.From),
					Color = zone.Color,
					Material = Enum.Material.SmoothPlastic,
					Parent = field,
				})
			end
			local beam = decor({
				Name = "ArchBeam",
				Size = Vector3.new(WIDTH, 6, 6),
				Position = Vector3.new(0, 42, -zone.From),
				Color = zone.Color,
				Material = Enum.Material.Neon,
				Parent = field,
			})
			label(beam, zone.Name, Config.Theme.White, Vector2.new(60, 14), Vector3.new(0, 12, 0))
		end
	end
end

local function buildMarkers(field: Model)
	for z = MARKER_EVERY, FIELD_LENGTH - MARKER_EVERY, MARKER_EVERY do
		local zone = zoneAt(z)
		decor({
			Name = "Line",
			Size = Vector3.new(WIDTH, 0.2, 2),
			Position = Vector3.new(0, 0.1, -z),
			Color = Config.Theme.White,
			Material = Enum.Material.SmoothPlastic,
			Parent = field,
		})
		for _, side in { -1, 1 } do
			local post = decor({
				Name = "Marker",
				Size = Vector3.new(2, 10, 2),
				Position = Vector3.new(side * (WIDTH / 2 - 4), 5, -z),
				Color = zone.Color,
				Parent = field,
			})
			label(post, tostring(z), Config.Theme.White, Vector2.new(16, 8), Vector3.new(0, 9, 0))
		end
	end
end

local function buildScenery(field: Model)
	local colors = { Config.Theme.Pink, Config.Theme.Yellow, Config.Theme.Blue, Config.Theme.Purple, Config.Theme.Orange }
	-- Chunky cartoon trees along both sides.
	for z = 0, 3000, 45 do
		for _, side in { -1, 1 } do
			local x = side * (WIDTH / 2 + rng:NextNumber(12, 60))
			local h = rng:NextNumber(10, 18)
			local pz = -(z + rng:NextNumber(0, 30))
			decor({
				Name = "Trunk",
				ClassName = "Part",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(h, 3, 3),
				CFrame = CFrame.new(x, h / 2, pz) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(120, 80, 50),
				Parent = field,
			})
			local r = rng:NextNumber(10, 16)
			decor({
				Name = "Leaves",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * r,
				Position = Vector3.new(x, h + r / 3, pz),
				Color = Color3.fromRGB(70, 190, 90):Lerp(colors[rng:NextInteger(1, #colors)], 0.15),
				Parent = field,
			})
		end
	end
	-- Floating clouds and balloons give the sky some life.
	for _ = 1, 70 do
		local z = -rng:NextNumber(0, FIELD_LENGTH)
		local x = rng:NextNumber(-600, 600)
		local y = rng:NextNumber(120, 260)
		for _ = 1, 3 do
			decor({
				Name = "Cloud",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * rng:NextNumber(30, 55),
				Position = Vector3.new(x + rng:NextNumber(-30, 30), y + rng:NextNumber(-8, 8), z + rng:NextNumber(-20, 20)),
				Color = Config.Theme.White,
				Material = Enum.Material.SmoothPlastic,
				Transparency = 0.1,
				CastShadow = false,
				Parent = field,
			})
		end
	end
	for _ = 1, 40 do
		decor({
			Name = "Balloon",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(6, 7, 6),
			Position = Vector3.new(rng:NextNumber(-WIDTH, WIDTH), rng:NextNumber(30, 90), -rng:NextNumber(50, 2500)),
			Color = colors[rng:NextInteger(1, #colors)],
			Material = Enum.Material.SmoothPlastic,
			Reflectance = 0.1,
			Parent = field,
		})
	end
end

local function buildLaunchPad(field: Model)
	local pad = part({
		Name = "LaunchPad",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.2, 30, 30),
		CFrame = CFrame.new(0, 0.6, 20) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Config.Theme.Yellow,
		Material = Enum.Material.SmoothPlastic,
		Parent = field,
	})
	decor({
		Name = "PadRing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.3, 22, 22),
		CFrame = pad.CFrame,
		Color = Config.Theme.Orange,
		Material = Enum.Material.Neon,
		Parent = field,
	})
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "ThrowSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.lookAt(Vector3.new(0, 1.4, 20), Vector3.new(0, 1.4, -100))
	spawn.Color = Config.Theme.Pink
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Duration = 0
	spawn.Parent = field
	-- An arrow pointing the way to throw.
	local arrow = decor({
		Name = "Arrow",
		Size = Vector3.new(8, 0.3, 26),
		Position = Vector3.new(0, 0.2, -22),
		Color = Config.Theme.White,
		Material = Enum.Material.Neon,
		Parent = field,
	})
	label(arrow, "THROW THIS WAY!", Config.Theme.Yellow, Vector2.new(40, 8), Vector3.new(0, 10, 0))
end

local function setupLighting()
	if Lighting:FindFirstChildOfClass("ColorCorrectionEffect") then
		return -- someone already tuned the lighting by hand
	end
	Lighting.ClockTime = 14
	Lighting.Brightness = 3
	Lighting.Ambient = Color3.fromRGB(90, 90, 110)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 170)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Saturation = 0.3
	cc.Contrast = 0.1
	cc.Brightness = 0.03
	cc.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.6
	bloom.Size = 30
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.06
	rays.Parent = Lighting
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.25
	atmosphere.Haze = 1
	atmosphere.Color = Color3.fromRGB(200, 225, 255)
	atmosphere.Decay = Color3.fromRGB(150, 180, 255)
	atmosphere.Parent = Lighting
end

function World.Build()
	setupLighting()
	if Workspace:FindFirstChild("ThrowField") then
		return
	end

	-- The default Baseplate would overlap our ground, so remove it while playing.
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end

	local field = Instance.new("Model")
	field.Name = "ThrowField"
	buildGround(field)
	buildMarkers(field)
	buildScenery(field)
	buildLaunchPad(field)
	field.Parent = Workspace
end

return World
