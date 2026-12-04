--!strict
-- Builds a bright, colorful throwing field and sets up lighting when the
-- game starts, so the game looks good before any map is built by hand.
-- Once you build your own map in Studio, put a Model named "ThrowField" in
-- Workspace and the field part of this is skipped (lighting still applies
-- unless Lighting already has a ColorCorrection effect in it).

local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local World = {}

local FIELD_LENGTH = 8000
local MAX_PART = 2000 -- parts can be at most 2048 studs long
local WIDTH = 320 -- the lane players throw down
local GROUND_WIDTH = 1000 -- lane plus scenery on both sides
local MARKER_EVERY = 100
local START_Z = 40 -- the field starts a little behind the spawn

local rng = Random.new(7)

-- Thrown objects ("Projectiles") fly through the glass barrier ("Barrier").
local BARRIER_GROUP = "Barrier"
World.ProjectileGroup = "Projectiles"
for _, group in { BARRIER_GROUP, World.ProjectileGroup } do
	if not PhysicsService:IsCollisionGroupRegistered(group) then
		PhysicsService:RegisterCollisionGroup(group)
	end
end
PhysicsService:CollisionGroupSetCollidable(BARRIER_GROUP, World.ProjectileGroup, false)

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

-- How each zone looks: lane is the throwing area, side is the land beside it.
local ZONE_STYLE: { [string]: { Lane: Color3, Side: Color3, Material: Enum.Material } } = {
	Backyard = { Lane = Color3.fromRGB(110, 200, 90), Side = Color3.fromRGB(90, 175, 75), Material = Enum.Material.Grass },
	Park = { Lane = Color3.fromRGB(130, 210, 95), Side = Color3.fromRGB(100, 185, 80), Material = Enum.Material.Grass },
	Town = { Lane = Color3.fromRGB(150, 205, 100), Side = Color3.fromRGB(120, 180, 90), Material = Enum.Material.Grass },
	City = { Lane = Color3.fromRGB(120, 125, 140), Side = Color3.fromRGB(95, 100, 115), Material = Enum.Material.Concrete },
	Mountains = { Lane = Color3.fromRGB(95, 160, 85), Side = Color3.fromRGB(80, 135, 75), Material = Enum.Material.Grass },
	Ocean = { Lane = Color3.fromRGB(45, 150, 235), Side = Color3.fromRGB(30, 120, 210), Material = Enum.Material.SmoothPlastic },
	["Space?!"] = { Lane = Color3.fromRGB(45, 35, 85), Side = Color3.fromRGB(30, 25, 60), Material = Enum.Material.Slate },
}

local function styleOf(zone): { Lane: Color3, Side: Color3, Material: Enum.Material }
	return ZONE_STYLE[zone.Name] or { Lane = zone.Color, Side = zone.Color, Material = Enum.Material.Grass }
end

local function zoneRange(i: number): (number, number)
	local zone = Config.Zones[i]
	local from = if i == 1 then -START_Z else zone.From
	local to = if Config.Zones[i + 1] then Config.Zones[i + 1].From else FIELD_LENGTH
	return from, math.min(to, FIELD_LENGTH)
end

local function buildGround(field: Model)
	-- Each zone gets a lane (where throws land) and wide land on both sides
	-- for scenery, split into pieces so no part is too long.
	local sideWidth = (GROUND_WIDTH - WIDTH) / 2
	for i, zone in Config.Zones do
		if zone.From >= FIELD_LENGTH then
			break
		end
		local style = styleOf(zone)
		local from, to = zoneRange(i)
		local z = from
		while z < to do
			local len = math.min(MAX_PART, to - z)
			local cz = -(z + len / 2)
			part({
				Name = "Ground",
				Size = Vector3.new(WIDTH, 4, len),
				Position = Vector3.new(0, -2, cz),
				Color = style.Lane,
				Material = style.Material,
				Reflectance = if zone.Name == "Ocean" then 0.15 else 0,
				Parent = field,
			})
			for _, side in { -1, 1 } do
				part({
					Name = "SideGround",
					Size = Vector3.new(sideWidth, 4, len),
					Position = Vector3.new(side * (WIDTH / 2 + sideWidth / 2), -2, cz),
					Color = style.Side,
					Material = style.Material,
					Reflectance = if zone.Name == "Ocean" then 0.15 else 0,
					Parent = field,
				})
			end
			z += len
		end
	end
end

local function buildMarkers(field: Model)
	-- A line across the field every 100 studs, with one sign hovering over
	-- its middle showing the distance in that zone's color.
	for z = MARKER_EVERY, FIELD_LENGTH - MARKER_EVERY, MARKER_EVERY do
		local zone = zoneAt(z)
		local line = decor({
			Name = "Line",
			Size = Vector3.new(WIDTH, 0.2, 2),
			Position = Vector3.new(0, 0.1, -z),
			Color = Config.Theme.White,
			Material = Enum.Material.SmoothPlastic,
			Parent = field,
		})
		local gui = Instance.new("BillboardGui")
		gui.Name = "DistanceSign"
		gui.Size = UDim2.fromScale(26, 11)
		gui.StudsOffset = Vector3.new(0, 22, 0)
		gui.LightInfluence = 0
		gui.MaxDistance = 2500
		gui.Parent = line
		local board = Instance.new("TextLabel")
		board.Size = UDim2.fromScale(1, 1)
		board.BackgroundColor3 = zone.Color
		board.Text = tostring(z)
		board.TextScaled = true
		board.Font = Enum.Font.FredokaOne
		board.TextColor3 = Config.Theme.White
		board.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.25, 0)
		corner.Parent = board
		local outline = Instance.new("UIStroke")
		outline.Thickness = 4
		outline.Color = Config.Theme.Ink
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		outline.Parent = board
		local textOutline = Instance.new("UIStroke")
		textOutline.Thickness = 3
		textOutline.Color = Config.Theme.Ink
		textOutline.Parent = board
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0.12, 0)
		pad.PaddingBottom = UDim.new(0.12, 0)
		pad.Parent = board
	end
end

-- Scenery -------------------------------------------------------------------------
-- Every zone has a "wall" of scenery right beside the lane (trees, buildings,
-- pines, palms, crystals) and bigger landmarks farther out.

local LANE_EDGE = WIDTH / 2
local PASTELS = {
	Color3.fromRGB(255, 170, 170), Color3.fromRGB(255, 220, 140), Color3.fromRGB(170, 220, 255),
	Color3.fromRGB(200, 170, 255), Color3.fromRGB(170, 240, 190), Color3.fromRGB(255, 190, 120),
}

local function pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

local function tree(field: Model, x: number, z: number, scale: number)
	local h = rng:NextNumber(10, 16) * scale
	decor({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h, 3 * scale, 3 * scale),
		CFrame = CFrame.new(x, h / 2, z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(120, 80, 50),
		Parent = field,
	})
	local r = rng:NextNumber(14, 20) * scale
	decor({
		Name = "Leaves",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * r,
		Position = Vector3.new(x, h + r / 3, z),
		Color = Color3.fromRGB(rng:NextInteger(60, 95), rng:NextInteger(170, 205), rng:NextInteger(70, 95)),
		Parent = field,
	})
end

local function pine(field: Model, x: number, z: number)
	local s = rng:NextNumber(0.9, 1.4)
	decor({
		Name = "Trunk",
		Size = Vector3.new(2.5, 8 * s, 2.5),
		Position = Vector3.new(x, 4 * s, z),
		Color = Color3.fromRGB(110, 75, 45),
		Parent = field,
	})
	for i, w in { 16, 12, 8 } do
		decor({
			Name = "PineLayer",
			Size = Vector3.new(w * s, 7 * s, w * s),
			CFrame = CFrame.new(x, (4 + i * 6) * s, z) * CFrame.Angles(0, math.rad(45), 0),
			Color = Color3.fromRGB(40, 120 + i * 10, 70),
			Parent = field,
		})
	end
end

local function palm(field: Model, x: number, z: number)
	local h = rng:NextNumber(16, 24)
	local lean = math.rad(rng:NextNumber(-12, 12))
	local top = CFrame.new(x, 0, z) * CFrame.Angles(0, 0, lean) * CFrame.new(0, h, 0)
	decor({
		Name = "Island",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.5, 26, 26),
		CFrame = CFrame.new(x, 0.3, z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(245, 220, 150),
		Material = Enum.Material.Sand,
		Parent = field,
	})
	decor({
		Name = "PalmTrunk",
		Size = Vector3.new(2, h, 2),
		CFrame = CFrame.new(x, 0, z) * CFrame.Angles(0, 0, lean) * CFrame.new(0, h / 2, 0),
		Color = Color3.fromRGB(165, 120, 70),
		Parent = field,
	})
	for i = 0, 4 do
		decor({
			Name = "Frond",
			Size = Vector3.new(12, 0.8, 3),
			CFrame = top * CFrame.Angles(0, math.rad(i * 72), math.rad(-20)) * CFrame.new(5, 0, 0),
			Color = Color3.fromRGB(60, 180, 80),
			Parent = field,
		})
	end
end

local function house(field: Model, x: number, z: number, side: number)
	local w, d, h = rng:NextNumber(22, 30), rng:NextNumber(20, 28), rng:NextNumber(12, 18)
	decor({ Name = "House", Size = Vector3.new(w, h, d), Position = Vector3.new(x, h / 2, z), Color = pick(PASTELS), Parent = field })
	local roof = w * 0.75
	decor({
		Name = "Roof",
		Size = Vector3.new(roof, roof, d + 2),
		CFrame = CFrame.new(x, h, z) * CFrame.Angles(0, 0, math.rad(45)),
		Color = pick({ Color3.fromRGB(210, 70, 60), Color3.fromRGB(80, 90, 160), Color3.fromRGB(120, 70, 50) }),
		Parent = field,
	})
	decor({
		Name = "Door",
		Size = Vector3.new(0.4, 8, 5),
		Position = Vector3.new(x - side * (w / 2 + 0.2), 4, z),
		Color = Color3.fromRGB(110, 70, 40),
		Parent = field,
	})
end

local function skyscraper(field: Model, x: number, z: number, side: number, tall: number)
	local w, d = rng:NextNumber(28, 44), rng:NextNumber(28, 44)
	local h = rng:NextNumber(50, 110) * tall
	local b = decor({
		Name = "Building",
		Size = Vector3.new(w, h, d),
		Position = Vector3.new(x, h / 2, z),
		Color = pick(PASTELS):Lerp(Color3.fromRGB(150, 160, 180), 0.35),
		Material = Enum.Material.SmoothPlastic,
		Parent = field,
	})
	-- Lit windows on the side facing the lane.
	local gui = Instance.new("SurfaceGui")
	gui.Face = if side < 0 then Enum.NormalId.Right else Enum.NormalId.Left
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 4
	gui.LightInfluence = 0.3
	gui.Parent = b
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(20, 26)
	grid.CellPadding = UDim2.fromOffset(16, 22)
	grid.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingTop = UDim.new(0, 18)
	pad.Parent = gui
	local count = math.floor(d * 4 / 36) * math.floor(h * 4 / 48)
	for _ = 1, math.min(count, 300) do
		local win = Instance.new("Frame")
		win.BorderSizePixel = 0
		win.BackgroundColor3 = if rng:NextNumber() < 0.6 then Color3.fromRGB(255, 235, 150) else Color3.fromRGB(90, 120, 170)
		win.Parent = gui
	end
	-- A rooftop light on the tall ones.
	if h > 120 then
		decor({ Name = "RoofLight", Size = Vector3.new(4, 4, 4), Position = Vector3.new(x, h + 2, z), Color = Config.Theme.Pink, Material = Enum.Material.Neon, Parent = field })
	end
end

local function mountain(field: Model, x: number, z: number, size: number)
	-- A big block turned 45 degrees and half-buried makes a ridge; a smaller
	-- white one on top is the snow.
	local depth = size * rng:NextNumber(0.6, 1)
	local spin = CFrame.Angles(0, math.rad(rng:NextNumber(-25, 25)), 0)
	decor({
		Name = "Mountain",
		Size = Vector3.new(size, size, depth),
		CFrame = CFrame.new(x, 0, z) * spin * CFrame.Angles(0, 0, math.rad(45)),
		Color = Color3.fromRGB(rng:NextInteger(120, 145), rng:NextInteger(125, 145), rng:NextInteger(140, 165)),
		Material = Enum.Material.Rock,
		Parent = field,
	})
	local snow = size * 0.3
	local peak = size * 0.7071
	decor({
		Name = "Snow",
		Size = Vector3.new(snow, snow, depth + 1),
		CFrame = CFrame.new(x, peak - snow * 0.7071 + 0.5, z) * spin * CFrame.Angles(0, 0, math.rad(45)),
		Color = Color3.fromRGB(250, 252, 255),
		Material = Enum.Material.Snow,
		Parent = field,
	})
end

local function crystal(field: Model, x: number, z: number)
	local h = rng:NextNumber(10, 30)
	decor({
		Name = "Crystal",
		Size = Vector3.new(h / 3, h, h / 3),
		CFrame = CFrame.new(x, h / 2 - 2, z) * CFrame.Angles(math.rad(rng:NextNumber(-15, 15)), math.rad(rng:NextNumber(0, 90)), math.rad(rng:NextNumber(-15, 15))),
		Color = pick({ Config.Theme.Pink, Config.Theme.Purple, Config.Theme.Blue, Config.Theme.Green }),
		Material = Enum.Material.Neon,
		Parent = field,
	})
end

local function planet(field: Model, position: Vector3)
	local r = rng:NextNumber(40, 120)
	decor({
		Name = "Planet",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * r,
		Position = position,
		Color = pick({ Config.Theme.Orange, Config.Theme.Purple, Config.Theme.Pink, Config.Theme.Blue }),
		Parent = field,
	})
	if rng:NextNumber() < 0.5 then
		decor({
			Name = "Ring",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.6, r * 1.8, r * 1.8),
			CFrame = CFrame.new(position) * CFrame.Angles(math.rad(70), 0, math.rad(10)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Config.Theme.Yellow,
			Material = Enum.Material.Neon,
			Transparency = 0.3,
			Parent = field,
		})
	end
end

-- Calls fn(x, z, side) along both edges of the lane between two distances.
local function alongSides(from: number, to: number, step: number, minOut: number, maxOut: number, fn: (number, number, number) -> ())
	local z = math.max(from, -START_Z + 5)
	while z < to do
		for _, side in { -1, 1 } do
			local x = side * (LANE_EDGE + rng:NextNumber(minOut, maxOut))
			fn(x, -(z + rng:NextNumber(0, step * 0.6)), side)
		end
		z += step
	end
end

local function buildScenery(field: Model)
	for i, zone in Config.Zones do
		if zone.From >= FIELD_LENGTH then
			break
		end
		local from, to = zoneRange(i)
		local name = zone.Name
		if name == "Backyard" or name == "Park" or name == "Town" then
			-- Two rows of trees make a leafy wall along the lane.
			alongSides(from, to, 14, 6, 22, function(x, z)
				tree(field, x, z, 1)
			end)
			alongSides(from, to, 18, 24, 50, function(x, z)
				tree(field, x, z, 1.3)
			end)
			if name == "Town" then
				alongSides(from, to, 45, 70, 200, function(x, z, side)
					house(field, x, z, side)
				end)
			else
				alongSides(from, to, 30, 60, 300, function(x, z)
					tree(field, x, z, rng:NextNumber(1, 1.6))
				end)
			end
		elseif name == "City" then
			alongSides(from, to, 46, 26, 34, function(x, z, side)
				skyscraper(field, x, z, side, 1)
			end)
			alongSides(from, to, 60, 90, 300, function(x, z, side)
				skyscraper(field, x, z, side, 1.8)
			end)
		elseif name == "Mountains" then
			alongSides(from, to, 20, 6, 30, function(x, z)
				pine(field, x, z)
			end)
			alongSides(from, to, 170, 260, 420, function(x, z)
				mountain(field, x, z, rng:NextNumber(150, 300))
			end)
		elseif name == "Ocean" then
			alongSides(from, to, 70, 10, 40, function(x, z)
				palm(field, x, z)
			end)
		else
			alongSides(from, to, 25, 6, 40, function(x, z)
				crystal(field, x, z)
			end)
			for _ = 1, 10 do
				planet(field, Vector3.new(rng:NextNumber(-500, 500), rng:NextNumber(120, 320), -rng:NextNumber(from + 200, to)))
			end
		end
	end

	-- Clouds and balloons in the sky (not over the space zone).
	local skyEnd = Config.Zones[#Config.Zones].From
	for _ = 1, 45 do
		local z = -rng:NextNumber(0, skyEnd)
		local x = rng:NextNumber(-500, 500)
		local y = rng:NextNumber(140, 260)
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
	for _ = 1, 30 do
		decor({
			Name = "Balloon",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(6, 7, 6),
			Position = Vector3.new(rng:NextNumber(-LANE_EDGE, LANE_EDGE), rng:NextNumber(30, 90), -rng:NextNumber(50, 1500)),
			Color = pick({ Config.Theme.Pink, Config.Theme.Yellow, Config.Theme.Blue, Config.Theme.Purple, Config.Theme.Orange }),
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
	decor({
		Name = "Arrow",
		Size = Vector3.new(8, 0.3, 26),
		Position = Vector3.new(0, 0.2, -22),
		Color = Config.Theme.White,
		Material = Enum.Material.Neon,
		Parent = field,
	})

	-- Glass walls around the launch pad keep players from walking onto the
	-- field. Thrown objects pass straight through them (see collision groups).
	local PEN_HALF_X, PEN_FRONT, PEN_BACK, PEN_HEIGHT = 18, 4, 38, 14
	local penDepth = PEN_BACK - PEN_FRONT
	local walls = {
		{ Size = Vector3.new(PEN_HALF_X * 2, PEN_HEIGHT, 1), Pos = Vector3.new(0, PEN_HEIGHT / 2, PEN_FRONT) },
		{ Size = Vector3.new(PEN_HALF_X * 2, PEN_HEIGHT, 1), Pos = Vector3.new(0, PEN_HEIGHT / 2, PEN_BACK) },
		{ Size = Vector3.new(1, PEN_HEIGHT, penDepth), Pos = Vector3.new(-PEN_HALF_X, PEN_HEIGHT / 2, PEN_FRONT + penDepth / 2) },
		{ Size = Vector3.new(1, PEN_HEIGHT, penDepth), Pos = Vector3.new(PEN_HALF_X, PEN_HEIGHT / 2, PEN_FRONT + penDepth / 2) },
	}
	for _, w in walls do
		part({
			Name = "Barrier",
			Size = w.Size,
			Position = w.Pos,
			Color = Color3.fromRGB(180, 230, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.75,
			CanTouch = false,
			CanQuery = false,
			CollisionGroup = BARRIER_GROUP,
			Parent = field,
		})
		decor({
			Name = "BarrierRail",
			Size = Vector3.new(w.Size.X + 0.4, 0.8, w.Size.Z + 0.4),
			Position = w.Pos + Vector3.new(0, PEN_HEIGHT / 2, 0),
			Color = Config.Theme.Pink,
			Material = Enum.Material.Neon,
			Parent = field,
		})
	end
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
	atmosphere.Density = 0.18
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
