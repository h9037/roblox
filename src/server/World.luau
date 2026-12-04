--!strict
-- Builds the whole throwing field when the game starts: ground, distance
-- signs, themed scenery for every zone, the launch pen and the lighting.
-- Zones are listed in src/shared/Config.luau; each zone's look is in
-- ZONE_STYLE and its scenery in SCENERY below. Add a zone by adding an entry
-- to Config.Zones and (optionally) a style and scenery builder here.
--
-- If you build your own map by hand, put a Model named "ThrowField" in
-- Workspace and this is skipped (lighting still applies unless Lighting
-- already has a ColorCorrection effect in it).

local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = Config.Theme

local World = {}

local FIELD_LENGTH = Config.FieldLength
local MAX_PART = 2000 -- parts can be at most 2048 studs long
local WIDTH = 320 -- the lane players throw down
local GROUND_WIDTH = 1200 -- lane plus scenery on both sides
local LANE_EDGE = WIDTH / 2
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

-- Part helpers --------------------------------------------------------------------

local currentParent: Instance? = nil

local function part(props: { [string]: any }): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	-- Roblox balls are always perfectly round. For a stretched ball (an
	-- oval), use a block with a sphere mesh inside instead.
	local size = props.Size :: Vector3?
	local oval = props.Shape == Enum.PartType.Ball and size ~= nil and (size.X ~= size.Y or size.Y ~= size.Z)
	if props.Shape and not oval then
		(p :: any).Shape = props.Shape -- set shape before size so the size sticks
	end
	for k, v in props do
		if k ~= "ClassName" and k ~= "Shape" then
			(p :: any)[k] = v
		end
	end
	if oval then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	if not props.Parent then
		p.Parent = currentParent
	end
	return p
end

-- Decorations never stop a throw: no collisions, no touches.
local function decor(props: { [string]: any }): BasePart
	props.CanCollide = false
	props.CanTouch = false
	props.CanQuery = false
	return part(props)
end

local function pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

local function vary(color: Color3, amount: number): Color3
	local h, s, v = color:ToHSV()
	return Color3.fromHSV(h, s, math.clamp(v + rng:NextNumber(-amount, amount), 0, 1))
end

local PASTELS = {
	Color3.fromRGB(255, 170, 170), Color3.fromRGB(255, 220, 140), Color3.fromRGB(170, 220, 255),
	Color3.fromRGB(200, 170, 255), Color3.fromRGB(170, 240, 190), Color3.fromRGB(255, 190, 120),
}
local CANDY = { Theme.Pink, Color3.fromRGB(120, 220, 255), Color3.fromRGB(255, 240, 120), Color3.fromRGB(190, 140, 255), Color3.fromRGB(140, 240, 160) }

local function zoneAt(distance: number)
	local current = Config.Zones[1]
	for _, zone in Config.Zones do
		if distance >= zone.From then
			current = zone
		end
	end
	return current
end

local function zoneRange(i: number): (number, number)
	local zone = Config.Zones[i]
	local from = if i == 1 then -START_Z else zone.From
	local to = if Config.Zones[i + 1] then Config.Zones[i + 1].From else FIELD_LENGTH
	return from, math.min(to, FIELD_LENGTH)
end

-- Ground ---------------------------------------------------------------------------

type Style = { Lane: Color3, Side: Color3, Material: Enum.Material, Shiny: number? }

local ZONE_STYLE: { [string]: Style } = {
	Backyard = { Lane = Color3.fromRGB(110, 200, 90), Side = Color3.fromRGB(90, 175, 75), Material = Enum.Material.Grass },
	Park = { Lane = Color3.fromRGB(130, 210, 95), Side = Color3.fromRGB(100, 185, 80), Material = Enum.Material.Grass },
	Town = { Lane = Color3.fromRGB(150, 205, 100), Side = Color3.fromRGB(150, 150, 160), Material = Enum.Material.Grass },
	City = { Lane = Color3.fromRGB(120, 125, 140), Side = Color3.fromRGB(95, 100, 115), Material = Enum.Material.Concrete },
	Farm = { Lane = Color3.fromRGB(170, 200, 90), Side = Color3.fromRGB(150, 110, 70), Material = Enum.Material.Grass },
	Desert = { Lane = Color3.fromRGB(240, 210, 140), Side = Color3.fromRGB(225, 190, 120), Material = Enum.Material.Sand },
	Waterfalls = { Lane = Color3.fromRGB(95, 175, 90), Side = Color3.fromRGB(70, 150, 90), Material = Enum.Material.Grass },
	Tundra = { Lane = Color3.fromRGB(235, 245, 255), Side = Color3.fromRGB(215, 230, 245), Material = Enum.Material.Snow },
	Ocean = { Lane = Color3.fromRGB(45, 150, 235), Side = Color3.fromRGB(30, 120, 210), Material = Enum.Material.SmoothPlastic, Shiny = 0.15 },
	Volcano = { Lane = Color3.fromRGB(70, 55, 55), Side = Color3.fromRGB(45, 35, 35), Material = Enum.Material.Basalt },
	["Candy Land"] = { Lane = Color3.fromRGB(255, 190, 220), Side = Color3.fromRGB(200, 240, 255), Material = Enum.Material.SmoothPlastic },
	["Sky Islands"] = { Lane = Color3.fromRGB(250, 250, 255), Side = Color3.fromRGB(235, 240, 255), Material = Enum.Material.SmoothPlastic },
	Space = { Lane = Color3.fromRGB(45, 35, 85), Side = Color3.fromRGB(30, 25, 60), Material = Enum.Material.Slate },
	["Asteroid Belt"] = { Lane = Color3.fromRGB(110, 100, 115), Side = Color3.fromRGB(70, 65, 80), Material = Enum.Material.Slate },
	["Alien World"] = { Lane = Color3.fromRGB(110, 220, 110), Side = Color3.fromRGB(150, 80, 200), Material = Enum.Material.Grass },
	Galaxy = { Lane = Color3.fromRGB(60, 20, 110), Side = Color3.fromRGB(25, 10, 50), Material = Enum.Material.Glass },
	["Cosmic Edge"] = { Lane = Color3.fromRGB(255, 220, 110), Side = Color3.fromRGB(255, 245, 210), Material = Enum.Material.SmoothPlastic, Shiny = 0.2 },
}

local function styleOf(zone): Style
	return ZONE_STYLE[zone.Name] or { Lane = zone.Color, Side = zone.Color, Material = Enum.Material.Grass }
end

local function buildGround()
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
				Reflectance = style.Shiny or 0,
			})
			for _, side in { -1, 1 } do
				part({
					Name = "SideGround",
					Size = Vector3.new(sideWidth, 4, len),
					Position = Vector3.new(side * (LANE_EDGE + sideWidth / 2), -2, cz),
					Color = style.Side,
					Material = style.Material,
					Reflectance = style.Shiny or 0,
				})
			end
			z += len
		end
	end
end

-- Distance signs ---------------------------------------------------------------------

local function markerDistances(): { number }
	-- Close lines near the start, spread out farther away.
	local list = {}
	local z = 100
	while z < FIELD_LENGTH do
		table.insert(list, z)
		z += if z < 1000 then 100 elseif z < 5000 then 250 elseif z < 25000 then 500 else 1000
	end
	return list
end

local function buildMarkers()
	for _, z in markerDistances() do
		local zone = zoneAt(z)
		local line = decor({
			Name = "Line",
			Size = Vector3.new(WIDTH, 0.2, 2),
			Position = Vector3.new(0, 0.1, -z),
			Color = Theme.White,
			Material = Enum.Material.SmoothPlastic,
		})
		local gui = Instance.new("BillboardGui")
		gui.Name = "DistanceSign"
		gui.Size = UDim2.fromScale(if z >= 10000 then 34 else 26, 11)
		gui.StudsOffset = Vector3.new(0, 22, 0)
		gui.LightInfluence = 0
		gui.MaxDistance = 3000
		gui.Parent = line
		local board = Instance.new("TextLabel")
		board.Size = UDim2.fromScale(1, 1)
		board.BackgroundColor3 = zone.Color
		board.Text = tostring(z)
		board.TextScaled = true
		board.Font = Enum.Font.FredokaOne
		board.TextColor3 = Theme.White
		board.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.25, 0)
		corner.Parent = board
		local outline = Instance.new("UIStroke")
		outline.Thickness = 4
		outline.Color = Theme.Ink
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		outline.Parent = board
		local textOutline = Instance.new("UIStroke")
		textOutline.Thickness = 3
		textOutline.Color = Theme.Ink
		textOutline.Parent = board
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0.12, 0)
		pad.PaddingBottom = UDim.new(0.12, 0)
		pad.Parent = board
	end
end

-- Scenery pieces ----------------------------------------------------------------------

local function tree(x: number, z: number, scale: number)
	local h = rng:NextNumber(10, 16) * scale
	decor({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h, 3 * scale, 3 * scale),
		CFrame = CFrame.new(x, h / 2, z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(120, 80, 50),
	})
	local r = rng:NextNumber(14, 20) * scale
	decor({
		Name = "Leaves",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * r,
		Position = Vector3.new(x, h + r / 3, z),
		Color = Color3.fromRGB(rng:NextInteger(60, 95), rng:NextInteger(170, 205), rng:NextInteger(70, 95)),
	})
end

local function pine(x: number, z: number, snowy: boolean)
	local s = rng:NextNumber(0.9, 1.5)
	decor({ Name = "Trunk", Size = Vector3.new(2.5, 8 * s, 2.5), Position = Vector3.new(x, 4 * s, z), Color = Color3.fromRGB(110, 75, 45) })
	for i, w in { 16, 12, 8 } do
		decor({
			Name = "PineLayer",
			Size = Vector3.new(w * s, 7 * s, w * s),
			CFrame = CFrame.new(x, (4 + i * 6) * s, z) * CFrame.Angles(0, math.rad(45), 0),
			Color = if snowy and i == 3 then Color3.fromRGB(245, 250, 255) else Color3.fromRGB(40, 120 + i * 10, 70),
		})
	end
end

local function house(x: number, z: number, side: number)
	local w, d, h = rng:NextNumber(26, 34), rng:NextNumber(24, 32), rng:NextNumber(14, 20)
	decor({ Name = "House", Size = Vector3.new(w, h, d), Position = Vector3.new(x, h / 2, z), Color = pick(PASTELS) })
	local roof = w * 0.75
	decor({
		Name = "Roof",
		Size = Vector3.new(roof, roof, d + 2),
		CFrame = CFrame.new(x, h, z) * CFrame.Angles(0, 0, math.rad(45)),
		Color = pick({ Color3.fromRGB(210, 70, 60), Color3.fromRGB(80, 90, 160), Color3.fromRGB(120, 70, 50) }),
	})
	-- Door and two windows on the side facing the lane.
	local face = x - side * (w / 2 + 0.2)
	decor({ Name = "Door", Size = Vector3.new(0.4, 9, 5), Position = Vector3.new(face, 4.5, z), Color = Color3.fromRGB(110, 70, 40) })
	for _, dz in { -8, 8 } do
		decor({ Name = "Window", Size = Vector3.new(0.4, 5, 5), Position = Vector3.new(face, h * 0.6, z + dz), Color = Color3.fromRGB(255, 240, 170), Material = Enum.Material.Neon })
	end
	-- A little white fence in front.
	decor({ Name = "Fence", Size = Vector3.new(1, 3, d + 6), Position = Vector3.new(face - side * 8, 1.5, z), Color = Theme.White })
end

local function skyscraper(x: number, z: number, side: number, tall: number)
	local w, d = rng:NextNumber(28, 44), rng:NextNumber(28, 44)
	local h = rng:NextNumber(50, 110) * tall
	local b = decor({
		Name = "Building",
		Size = Vector3.new(w, h, d),
		Position = Vector3.new(x, h / 2, z),
		Color = pick(PASTELS):Lerp(Color3.fromRGB(150, 160, 180), 0.35),
		Material = Enum.Material.SmoothPlastic,
	})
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
	for _ = 1, math.min(count, 200) do
		local win = Instance.new("Frame")
		win.BorderSizePixel = 0
		win.BackgroundColor3 = if rng:NextNumber() < 0.6 then Color3.fromRGB(255, 235, 150) else Color3.fromRGB(90, 120, 170)
		win.Parent = gui
	end
	if h > 120 then
		decor({ Name = "RoofLight", Size = Vector3.new(4, 4, 4), Position = Vector3.new(x, h + 2, z), Color = Theme.Pink, Material = Enum.Material.Neon })
	end
end

local function barn(x: number, z: number, side: number)
	local w, d, h = 40, 50, 26
	decor({ Name = "Barn", Size = Vector3.new(w, h, d), Position = Vector3.new(x, h / 2, z), Color = Color3.fromRGB(200, 50, 45) })
	decor({
		Name = "BarnRoof",
		Size = Vector3.new(w * 0.72, w * 0.72, d + 2),
		CFrame = CFrame.new(x, h, z) * CFrame.Angles(0, 0, math.rad(45)),
		Color = Color3.fromRGB(90, 70, 60),
	})
	decor({ Name = "BarnDoor", Size = Vector3.new(0.4, 16, 14), Position = Vector3.new(x - side * (w / 2 + 0.2), 8, z), Color = Theme.White })
	-- A silo next to it.
	decor({
		Name = "Silo",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(44, 16, 16),
		CFrame = CFrame.new(x + side * 32, 22, z + 10) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(200, 205, 215),
	})
	decor({ Name = "SiloTop", Shape = Enum.PartType.Ball, Size = Vector3.one * 16, Position = Vector3.new(x + side * 32, 44, z + 10), Color = Color3.fromRGB(200, 60, 50) })
end

local function hayBale(x: number, z: number)
	decor({
		Name = "HayBale",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(7, 9, 9),
		CFrame = CFrame.new(x, 4.5, z) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 180)), 0),
		Color = Color3.fromRGB(235, 200, 90),
	})
end

local function cropRows(x: number, z: number)
	for i = 0, 4 do
		decor({ Name = "Crops", Size = Vector3.new(4, 3, 60), Position = Vector3.new(x + i * 9, 1.5, z), Color = Color3.fromRGB(80, 170, 60), Material = Enum.Material.Grass })
	end
end

local function cactus(x: number, z: number)
	local h = rng:NextNumber(12, 24)
	local green = Color3.fromRGB(70, 160, 80)
	decor({ Name = "Cactus", Size = Vector3.new(4, h, 4), Position = Vector3.new(x, h / 2, z), Color = green })
	for _, dir in { -1, 1 } do
		if rng:NextNumber() < 0.75 then
			local armY = rng:NextNumber(h * 0.35, h * 0.65)
			decor({ Name = "CactusArm", Size = Vector3.new(6, 3, 3), Position = Vector3.new(x + dir * 4, armY, z), Color = green })
			decor({ Name = "CactusArm", Size = Vector3.new(3, 8, 3), Position = Vector3.new(x + dir * 6.5, armY + 4, z), Color = green })
		end
	end
end

local function pyramid(x: number, z: number, size: number)
	-- Stacked, shrinking blocks make a stepped pyramid.
	local steps = 8
	for i = 0, steps - 1 do
		local s = size * (1 - i / steps)
		decor({
			Name = "Pyramid",
			Size = Vector3.new(s, size / steps, s),
			Position = Vector3.new(x, (i + 0.5) * size / steps, z),
			Color = vary(Color3.fromRGB(225, 185, 110), 0.04),
			Material = Enum.Material.Sandstone,
		})
	end
end

local function mountain(x: number, z: number, size: number, snowy: boolean)
	local depth = size * rng:NextNumber(0.6, 1)
	local spin = CFrame.Angles(0, math.rad(rng:NextNumber(-25, 25)), 0)
	decor({
		Name = "Mountain",
		Size = Vector3.new(size, size, depth),
		CFrame = CFrame.new(x, 0, z) * spin * CFrame.Angles(0, 0, math.rad(45)),
		Color = if snowy then Color3.fromRGB(200, 215, 235) else Color3.fromRGB(rng:NextInteger(120, 145), rng:NextInteger(125, 145), rng:NextInteger(140, 165)),
		Material = Enum.Material.Rock,
	})
	local snow = size * (if snowy then 0.5 else 0.3)
	local peak = size * 0.7071
	decor({
		Name = "Snow",
		Size = Vector3.new(snow, snow, depth + 1),
		CFrame = CFrame.new(x, peak - snow * 0.7071 + 0.5, z) * spin * CFrame.Angles(0, 0, math.rad(45)),
		Color = Color3.fromRGB(250, 252, 255),
		Material = Enum.Material.Snow,
	})
end

local function snowman(x: number, z: number)
	local heights = { 5, 13, 19 }
	for i, r in { 10, 7.5, 5.5 } do
		decor({ Name = "Snowman", Shape = Enum.PartType.Ball, Size = Vector3.one * r, Position = Vector3.new(x, heights[i], z), Color = Theme.White, Material = Enum.Material.Snow })
	end
	decor({ Name = "Nose", Size = Vector3.new(3, 0.8, 0.8), Position = Vector3.new(x + (if x < 0 then 3 else -3), 19, z), Color = Theme.Orange })
end

local function iceBlock(x: number, z: number)
	local s = rng:NextNumber(10, 24)
	decor({
		Name = "Ice",
		Size = Vector3.new(s, s * rng:NextNumber(0.8, 1.6), s),
		CFrame = CFrame.new(x, s / 2, z) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 90)), math.rad(rng:NextNumber(-10, 10))),
		Color = Color3.fromRGB(170, 225, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
	})
end

local function palm(x: number, z: number)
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
	})
	decor({ Name = "PalmTrunk", Size = Vector3.new(2, h, 2), CFrame = CFrame.new(x, 0, z) * CFrame.Angles(0, 0, lean) * CFrame.new(0, h / 2, 0), Color = Color3.fromRGB(165, 120, 70) })
	for i = 0, 4 do
		decor({
			Name = "Frond",
			Size = Vector3.new(12, 0.8, 3),
			CFrame = top * CFrame.Angles(0, math.rad(i * 72), math.rad(-20)) * CFrame.new(5, 0, 0),
			Color = Color3.fromRGB(60, 180, 80),
		})
	end
end

local function boat(x: number, z: number)
	decor({ Name = "Hull", Size = Vector3.new(12, 5, 30), Position = Vector3.new(x, 1.5, z), Color = pick({ Theme.White, Theme.Orange, Color3.fromRGB(200, 60, 60) }) })
	decor({ Name = "Mast", Size = Vector3.new(1, 26, 1), Position = Vector3.new(x, 16, z), Color = Color3.fromRGB(120, 85, 50) })
	decor({ Name = "Sail", Size = Vector3.new(0.4, 18, 14), Position = Vector3.new(x + 0.8, 17, z + 2), Color = Theme.White })
end

local function volcano(x: number, z: number, size: number)
	-- Stacked cylinders narrowing to a glowing crater with smoke.
	local layers = 6
	for i = 0, layers - 1 do
		local r = size * (1 - i / (layers + 1))
		decor({
			Name = "Volcano",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(size / layers, r, r),
			CFrame = CFrame.new(x, (i + 0.5) * size / layers, z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = vary(Color3.fromRGB(70, 50, 45), 0.05),
			Material = Enum.Material.Basalt,
		})
	end
	decor({
		Name = "Crater",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2, size * 0.3, size * 0.3),
		CFrame = CFrame.new(x, size + 0.5, z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 100, 30),
		Material = Enum.Material.Neon,
	})
	local emitterPart = decor({ Name = "Smoke", Size = Vector3.one, Position = Vector3.new(x, size + 4, z), Transparency = 1 })
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(90, 80, 80))
	smoke.Size = NumberSequence.new(size * 0.1, size * 0.3)
	smoke.Transparency = NumberSequence.new(0.3, 1)
	smoke.Lifetime = NumberRange.new(4, 6)
	smoke.Speed = NumberRange.new(20, 30)
	smoke.Rate = 3
	smoke.Parent = emitterPart
end

local function lavaPool(x: number, z: number)
	local r = rng:NextNumber(20, 50)
	decor({
		Name = "Lava",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6, r, r),
		CFrame = CFrame.new(x, 0.1, z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 110, 30),
		Material = Enum.Material.Neon,
	})
end

local function lollipop(x: number, z: number)
	local h = rng:NextNumber(20, 40)
	decor({ Name = "Stick", Size = Vector3.new(1.5, h, 1.5), Position = Vector3.new(x, h / 2, z), Color = Theme.White })
	local r = rng:NextNumber(12, 20)
	decor({
		Name = "Candy",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3, r, r),
		CFrame = CFrame.new(x, h + r / 2 - 2, z) * CFrame.Angles(0, math.rad(90), 0),
		Color = pick(CANDY),
	})
end

local function gumdrop(x: number, z: number)
	local r = rng:NextNumber(8, 16)
	decor({ Name = "Gumdrop", Shape = Enum.PartType.Ball, Size = Vector3.one * r, Position = Vector3.new(x, r * 0.25, z), Color = pick(CANDY), Material = Enum.Material.Glass, Transparency = 0.1 })
end

local function candyCane(x: number, z: number)
	local h = rng:NextNumber(24, 40)
	for i = 0, 7 do
		decor({
			Name = "Cane",
			Size = Vector3.new(3, h / 8, 3),
			Position = Vector3.new(x, (i + 0.5) * h / 8, z),
			Color = if i % 2 == 0 then Color3.fromRGB(230, 40, 60) else Theme.White,
		})
	end
	decor({ Name = "CaneHook", Size = Vector3.new(10, 3, 3), Position = Vector3.new(x + 3.5, h, z), Color = Color3.fromRGB(230, 40, 60) })
end

-- A fluffy cloud: a wide flat base with lots of overlapping puffs on top,
-- biggest in the middle, so it reads as one cloud instead of loose balls.
local function cloudPuff(position: Vector3, size: number)
	local white = Color3.fromRGB(250, 252, 255)
	decor({
		Name = "CloudBase",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(size * 3.2, size * 0.7, size * 1.6),
		Position = position,
		Color = white,
		Material = Enum.Material.SmoothPlastic,
		CastShadow = false,
	})
	local puffs = rng:NextInteger(7, 10)
	for i = 1, puffs do
		local t = (i - 1) / (puffs - 1) * 2 - 1 -- -1 .. 1 across the cloud
		local s = size * (1.15 - math.abs(t) * 0.55) * rng:NextNumber(0.85, 1.1)
		decor({
			Name = "CloudPuff",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(s * 1.15, s, s),
			Position = position + Vector3.new(t * size * 1.25, s * 0.25 + rng:NextNumber(0, size * 0.15), rng:NextNumber(-size * 0.35, size * 0.35)),
			Color = white,
			Material = Enum.Material.SmoothPlastic,
			CastShadow = false,
		})
	end
end

local function floatingIsland(x: number, z: number)
	local y = rng:NextNumber(40, 140)
	local r = rng:NextNumber(30, 60)
	decor({
		Name = "IslandTop",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(6, r, r),
		CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(110, 200, 90),
		Material = Enum.Material.Grass,
	})
	decor({ Name = "IslandRock", Shape = Enum.PartType.Ball, Size = Vector3.one * (r * 0.8), Position = Vector3.new(x, y - r * 0.3, z), Color = Color3.fromRGB(140, 110, 80), Material = Enum.Material.Rock })
	decor({
		Name = "IslandTree",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * (r * 0.4),
		Position = Vector3.new(x + rng:NextNumber(-r / 4, r / 4), y + r * 0.25, z),
		Color = Color3.fromRGB(80, 190, 90),
	})
end

local function crystal(x: number, z: number)
	local h = rng:NextNumber(10, 30)
	decor({
		Name = "Crystal",
		Size = Vector3.new(h / 3, h, h / 3),
		CFrame = CFrame.new(x, h / 2 - 2, z) * CFrame.Angles(math.rad(rng:NextNumber(-15, 15)), math.rad(rng:NextNumber(0, 90)), math.rad(rng:NextNumber(-15, 15))),
		Color = pick({ Theme.Pink, Theme.Purple, Theme.Blue, Theme.Green }),
		Material = Enum.Material.Neon,
	})
end

local function planet(position: Vector3)
	local r = rng:NextNumber(60, 180)
	decor({ Name = "Planet", Shape = Enum.PartType.Ball, Size = Vector3.one * r, Position = position, Color = pick({ Theme.Orange, Theme.Purple, Theme.Pink, Theme.Blue }) })
	if rng:NextNumber() < 0.5 then
		decor({
			Name = "Ring",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.6, r * 1.8, r * 1.8),
			CFrame = CFrame.new(position) * CFrame.Angles(math.rad(70), 0, math.rad(10)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Theme.Yellow,
			Material = Enum.Material.Neon,
			Transparency = 0.3,
		})
	end
end

local function asteroid(position: Vector3)
	local r = rng:NextNumber(10, 45)
	local rock = decor({
		Name = "Asteroid",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(r, r * rng:NextNumber(0.7, 1), r * rng:NextNumber(0.8, 1.1)),
		CFrame = CFrame.new(position) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0),
		Color = pick({ Color3.fromRGB(120, 110, 105), Color3.fromRGB(95, 90, 95), Color3.fromRGB(140, 125, 110) }),
		Material = Enum.Material.Slate,
	})
	if rng:NextNumber() < 0.4 then
		decor({ Name = "Crater", Shape = Enum.PartType.Ball, Size = Vector3.one * r * 0.35, CFrame = rock.CFrame * CFrame.new(0, r * 0.35, -r * 0.25), Color = Color3.fromRGB(70, 65, 70), Material = Enum.Material.Slate })
	end
end

local function alienMushroom(x: number, z: number)
	local h = rng:NextNumber(14, 40)
	decor({ Name = "Stalk", Size = Vector3.new(h / 6, h, h / 6), Position = Vector3.new(x, h / 2, z), Color = Color3.fromRGB(230, 255, 220), Material = Enum.Material.SmoothPlastic })
	decor({
		Name = "Cap",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(h * 0.8, h * 0.35, h * 0.8),
		Position = Vector3.new(x, h, z),
		Color = pick({ Color3.fromRGB(120, 255, 120), Color3.fromRGB(200, 90, 255), Color3.fromRGB(60, 230, 230) }),
		Material = Enum.Material.Neon,
	})
end

local function starPillar(x: number, z: number, color: Color3)
	local h = rng:NextNumber(30, 90)
	decor({ Name = "Pillar", Size = Vector3.new(6, h, 6), Position = Vector3.new(x, h / 2, z), Color = color, Material = Enum.Material.Neon })
	decor({ Name = "Star", Shape = Enum.PartType.Ball, Size = Vector3.one * 12, Position = Vector3.new(x, h + 6, z), Color = Theme.White, Material = Enum.Material.Neon })
end

-- Farm animals and machines --------------------------------------------------------

local function legs(x: number, z: number, w: number, d: number, h: number, color: Color3, yaw: CFrame)
	for _, dx in { -1, 1 } do
		for _, dz in { -1, 1 } do
			decor({ Name = "Leg", Size = Vector3.new(w * 0.18, h, w * 0.18), CFrame = CFrame.new(x, h / 2, z) * yaw * CFrame.new(dx * w * 0.32, 0, dz * d * 0.35), Color = color })
		end
	end
end

local function cow(x: number, z: number)
	local yaw = CFrame.Angles(0, math.rad(rng:NextNumber(0, 360)), 0)
	local base = CFrame.new(x, 0, z) * yaw
	legs(x, z, 4, 7, 3, Color3.fromRGB(240, 240, 240), yaw)
	decor({ Name = "CowBody", Size = Vector3.new(4, 3.2, 7), CFrame = base * CFrame.new(0, 4.4, 0), Color = Color3.fromRGB(250, 250, 250) })
	for _ = 1, 3 do
		decor({ Name = "CowSpot", Size = Vector3.new(4.1, rng:NextNumber(1, 1.8), rng:NextNumber(1.2, 2.5)), CFrame = base * CFrame.new(0, 4.4 + rng:NextNumber(-0.6, 0.8), rng:NextNumber(-2.5, 2.5)), Color = Color3.fromRGB(35, 35, 40) })
	end
	decor({ Name = "CowHead", Size = Vector3.new(2.6, 2.6, 2.6), CFrame = base * CFrame.new(0, 5.6, -4.6), Color = Color3.fromRGB(250, 250, 250) })
	decor({ Name = "CowNose", Size = Vector3.new(2.4, 1.2, 1), CFrame = base * CFrame.new(0, 4.9, -6), Color = Color3.fromRGB(255, 170, 180) })
end

local function sheep(x: number, z: number)
	local yaw = CFrame.Angles(0, math.rad(rng:NextNumber(0, 360)), 0)
	local base = CFrame.new(x, 0, z) * yaw
	legs(x, z, 3, 4, 2, Color3.fromRGB(40, 40, 45), yaw)
	decor({ Name = "Wool", Shape = Enum.PartType.Ball, Size = Vector3.new(3.6, 3, 4.8), CFrame = base * CFrame.new(0, 3.2, 0), Color = Color3.fromRGB(245, 245, 240) })
	decor({ Name = "SheepHead", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.8, 2), CFrame = base * CFrame.new(0, 3.8, -2.6), Color = Color3.fromRGB(40, 40, 45) })
end

local function pig(x: number, z: number)
	local yaw = CFrame.Angles(0, math.rad(rng:NextNumber(0, 360)), 0)
	local base = CFrame.new(x, 0, z) * yaw
	local pink = Color3.fromRGB(255, 170, 185)
	legs(x, z, 3, 4, 1.4, pink, yaw)
	decor({ Name = "PigBody", Shape = Enum.PartType.Ball, Size = Vector3.new(3.2, 2.8, 4.6), CFrame = base * CFrame.new(0, 2.6, 0), Color = pink })
	decor({ Name = "Snout", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 1.4, 1.4), CFrame = base * CFrame.new(0, 2.8, -2.4) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(240, 130, 150) })
end

local function chicken(x: number, z: number)
	decor({ Name = "Chicken", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.6, 1.8), Position = Vector3.new(x, 0.9, z), Color = Theme.White })
	decor({ Name = "Comb", Size = Vector3.new(0.2, 0.5, 0.6), Position = Vector3.new(x, 1.9, z - 0.5), Color = Color3.fromRGB(220, 40, 40) })
end

local function tractor(x: number, z: number)
	local yaw = CFrame.Angles(0, math.rad(rng:NextNumber(0, 360)), 0)
	local base = CFrame.new(x, 0, z) * yaw
	local body = pick({ Color3.fromRGB(60, 160, 60), Color3.fromRGB(210, 50, 40) })
	decor({ Name = "TractorBody", Size = Vector3.new(5, 4, 10), CFrame = base * CFrame.new(0, 4, -1), Color = body })
	decor({ Name = "TractorCab", Size = Vector3.new(5, 5, 4), CFrame = base * CFrame.new(0, 8.5, 2), Color = body, Transparency = 0.2 })
	decor({ Name = "CabRoof", Size = Vector3.new(5.6, 0.6, 4.6), CFrame = base * CFrame.new(0, 11.2, 2), Color = Color3.fromRGB(240, 240, 240) })
	decor({ Name = "Exhaust", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 0.7, 0.7), CFrame = base * CFrame.new(1.6, 8, -4) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(60, 60, 60) })
	for _, side in { -1, 1 } do
		decor({ Name = "BigWheel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 7, 7), CFrame = base * CFrame.new(side * 3.3, 3.5, 2.5), Color = Color3.fromRGB(30, 30, 35) })
		decor({ Name = "SmallWheel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 4, 4), CFrame = base * CFrame.new(side * 3, 2, -4.5), Color = Color3.fromRGB(30, 30, 35) })
	end
end

local function windmill(x: number, z: number)
	decor({ Name = "WindmillTower", Size = Vector3.new(3, 46, 3), Position = Vector3.new(x, 23, z), Color = Color3.fromRGB(220, 220, 225), Material = Enum.Material.Metal })
	local hub = CFrame.new(x, 46, z + 2.5)
	decor({ Name = "Hub", Shape = Enum.PartType.Ball, Size = Vector3.one * 3, CFrame = hub, Color = Color3.fromRGB(200, 60, 50) })
	local spin = rng:NextNumber(0, 120)
	for i = 0, 2 do
		decor({ Name = "Blade", Size = Vector3.new(2.2, 18, 0.4), CFrame = hub * CFrame.Angles(0, 0, math.rad(spin + i * 120)) * CFrame.new(0, 9, 0), Color = Theme.White })
	end
end

-- Waterfalls ---------------------------------------------------------------------------

local function waterfall(x: number, z: number, side: number)
	local h = rng:NextNumber(90, 180)
	local w = rng:NextNumber(70, 130)
	local rock = Color3.fromRGB(rng:NextInteger(110, 135), rng:NextInteger(105, 125), rng:NextInteger(95, 115))
	-- The cliff, with the falling water on its face toward the lane.
	decor({ Name = "Cliff", Size = Vector3.new(60, h, w), Position = Vector3.new(x + side * 30, h / 2 - 2, z), Color = rock, Material = Enum.Material.Rock })
	decor({ Name = "CliffTop", Size = Vector3.new(64, 4, w + 4), Position = Vector3.new(x + side * 30, h, z), Color = Color3.fromRGB(80, 160, 80), Material = Enum.Material.Grass })
	local fallW = w * rng:NextNumber(0.3, 0.5)
	decor({
		Name = "Waterfall",
		Size = Vector3.new(2, h - 2, fallW),
		Position = Vector3.new(x - side * 1.2, h / 2, z),
		Color = Color3.fromRGB(130, 210, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
	})
	decor({ Name = "WaterShine", Size = Vector3.new(0.4, h - 4, fallW * 0.5), Position = Vector3.new(x - side * 2.4, h / 2, z), Color = Color3.fromRGB(230, 250, 255), Material = Enum.Material.Neon, Transparency = 0.5 })
	-- Pool and spray at the bottom.
	decor({
		Name = "Pool",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1, fallW * 1.6, fallW * 1.6),
		CFrame = CFrame.new(x - side * fallW * 0.6, 0.1, z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(60, 170, 240),
		Material = Enum.Material.Glass,
		Transparency = 0.15,
	})
	for _ = 1, 4 do
		local s = rng:NextNumber(8, 16)
		decor({
			Name = "Spray",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(s * 1.4, s * 0.7, s),
			Position = Vector3.new(x - side * rng:NextNumber(2, fallW * 0.5), s * 0.2, z + rng:NextNumber(-fallW * 0.4, fallW * 0.4)),
			Color = Theme.White,
			Transparency = 0.2,
			CastShadow = false,
		})
	end
end

-- Placement --------------------------------------------------------------------------

-- Calls fn(x, z, side) along both edges of the lane between two distances.
-- minOut/maxOut is how far outside the lane edge things go.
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

-- Far zones are seen at speed, so things there are spaced a bit wider to keep
-- the number of parts reasonable.
local function spacing(from: number): number
	return 1 + math.max(0, from) / 6000
end

local SCENERY: { [string]: (number, number) -> () } = {
	Backyard = function(from, to)
		alongSides(from, to, 14, 6, 22, function(x, z) tree(x, z, 1) end)
		alongSides(from, to, 18, 26, 60, function(x, z) tree(x, z, 1.3) end)
	end,
	Park = function(from, to)
		alongSides(from, to, 14, 6, 22, function(x, z) tree(x, z, 1) end)
		alongSides(from, to, 22, 30, 160, function(x, z) tree(x, z, rng:NextNumber(1, 1.6)) end)
	end,
	Town = function(from, to)
		-- Houses line the lane (no trees in front of them), trees behind.
		alongSides(from, to, 40, 24, 30, function(x, z, side) house(x, z, side) end)
		alongSides(from, to, 50, 75, 110, function(x, z, side) house(x, z, side) end)
		alongSides(from, to, 25, 130, 260, function(x, z) tree(x, z, 1.2) end)
	end,
	City = function(from, to)
		alongSides(from, to, 46, 26, 34, function(x, z, side) skyscraper(x, z, side, 1) end)
		alongSides(from, to, 60, 90, 380, function(x, z, side) skyscraper(x, z, side, 1.8) end)
	end,
	Farm = function(from, to)
		alongSides(from, to, 20, 4, 10, function(x, z)
			decor({ Name = "FencePost", Size = Vector3.new(1.5, 5, 1.5), Position = Vector3.new(x, 2.5, z), Color = Color3.fromRGB(150, 100, 60) })
		end)
		alongSides(from, to, 30, 20, 120, function(x, z) hayBale(x, z) end)
		alongSides(from, to, 140, 40, 60, function(x, z, side) barn(x, z, side) end)
		alongSides(from, to, 90, 140, 300, function(x, z) cropRows(x, z) end)
		-- Animals in the fields, plus tractors and windmills.
		alongSides(from, to, 26, 14, 110, function(x, z)
			local r = rng:NextNumber()
			if r < 0.35 then
				cow(x, z)
			elseif r < 0.6 then
				sheep(x, z)
			elseif r < 0.8 then
				pig(x, z)
			else
				for _ = 1, 3 do
					chicken(x + rng:NextNumber(-4, 4), z + rng:NextNumber(-4, 4))
				end
			end
		end)
		alongSides(from, to, 160, 20, 90, function(x, z) tractor(x, z) end)
		alongSides(from, to, 220, 110, 200, function(x, z) windmill(x, z) end)
	end,
	Desert = function(from, to)
		alongSides(from, to, 24 * spacing(from), 8, 80, function(x, z) cactus(x, z) end)
		alongSides(from, to, 300, 160, 300, function(x, z) pyramid(x, z, rng:NextNumber(80, 160)) end)
	end,
	Waterfalls = function(from, to)
		alongSides(from, to, 20 * spacing(from), 6, 30, function(x, z) pine(x, z, false) end)
		alongSides(from, to, 140, 60, 80, function(x, z, side) waterfall(x, z, side) end)
	end,
	Tundra = function(from, to)
		alongSides(from, to, 26 * spacing(from), 6, 30, function(x, z) pine(x, z, true) end)
		alongSides(from, to, 90, 30, 140, function(x, z)
			if rng:NextNumber() < 0.5 then
				snowman(x, z)
			else
				iceBlock(x, z)
			end
		end)
		alongSides(from, to, 200, 280, 440, function(x, z) mountain(x, z, rng:NextNumber(180, 340), true) end)
	end,
	Ocean = function(from, to)
		alongSides(from, to, 70 * spacing(from), 10, 40, function(x, z) palm(x, z) end)
		alongSides(from, to, 160, 60, 300, function(x, z) boat(x, z) end)
	end,
	Volcano = function(from, to)
		alongSides(from, to, 40 * spacing(from), 5, 150, function(x, z) lavaPool(x, z) end)
		alongSides(from, to, 30 * spacing(from), 5, 40, function(x, z) crystal(x, z) end)
		alongSides(from, to, 400, 220, 380, function(x, z) volcano(x, z, rng:NextNumber(140, 240)) end)
	end,
	["Candy Land"] = function(from, to)
		alongSides(from, to, 30 * spacing(from), 6, 40, function(x, z) lollipop(x, z) end)
		alongSides(from, to, 40 * spacing(from), 10, 200, function(x, z) gumdrop(x, z) end)
		alongSides(from, to, 60 * spacing(from), 40, 160, function(x, z) candyCane(x, z) end)
	end,
	["Sky Islands"] = function(from, to)
		alongSides(from, to, 60 * spacing(from), 0, 60, function(x, z) cloudPuff(Vector3.new(x, 6, z), 18) end)
		alongSides(from, to, 140, 40, 360, function(x, z) floatingIsland(x, z) end)
	end,
	Space = function(from, to)
		alongSides(from, to, 35 * spacing(from), 6, 60, function(x, z) crystal(x, z) end)
		for _ = 1, 16 do
			planet(Vector3.new(rng:NextNumber(-700, 700), rng:NextNumber(150, 450), -rng:NextNumber(from + 200, to)))
		end
	end,
	["Asteroid Belt"] = function(from, to)
		alongSides(from, to, 30 * spacing(from), 5, 220, function(x, z) asteroid(Vector3.new(x, rng:NextNumber(0, 6), z)) end)
		for _ = 1, 140 do
			asteroid(Vector3.new(rng:NextNumber(-600, 600), rng:NextNumber(60, 400), -rng:NextNumber(from, to)))
		end
	end,
	["Alien World"] = function(from, to)
		alongSides(from, to, 28 * spacing(from), 6, 160, function(x, z) alienMushroom(x, z) end)
		alongSides(from, to, 45 * spacing(from), 6, 60, function(x, z) crystal(x, z) end)
		for _ = 1, 10 do
			planet(Vector3.new(rng:NextNumber(-700, 700), rng:NextNumber(200, 450), -rng:NextNumber(from + 200, to)))
		end
	end,
	Galaxy = function(from, to)
		alongSides(from, to, 50 * spacing(from), 10, 200, function(x, z) starPillar(x, z, pick({ Theme.Purple, Theme.Pink, Theme.Blue })) end)
		for _ = 1, 18 do
			planet(Vector3.new(rng:NextNumber(-800, 800), rng:NextNumber(150, 500), -rng:NextNumber(from + 200, to)))
		end
	end,
	["Cosmic Edge"] = function(from, to)
		alongSides(from, to, 40 * spacing(from), 6, 120, function(x, z) starPillar(x, z, pick({ Theme.Yellow, Theme.Orange, Theme.White })) end)
		-- A giant glowing finish arch at the very end of the map.
		local endZ = -FIELD_LENGTH + 40
		for _, side in { -1, 1 } do
			decor({ Name = "EndPillar", Size = Vector3.new(20, 160, 20), Position = Vector3.new(side * (LANE_EDGE + 10), 80, endZ), Color = Theme.Yellow, Material = Enum.Material.Neon })
		end
		decor({ Name = "EndBeam", Size = Vector3.new(WIDTH + 40, 20, 20), Position = Vector3.new(0, 170, endZ), Color = Theme.Pink, Material = Enum.Material.Neon })
	end,
}

local function buildScenery()
	for i, zone in Config.Zones do
		if zone.From >= FIELD_LENGTH then
			break
		end
		local build = SCENERY[zone.Name]
		if build then
			local from, to = zoneRange(i)
			build(from, to)
		end
	end

	-- Clouds and balloons over the early zones.
	for _ = 1, 50 do
		cloudPuff(Vector3.new(rng:NextNumber(-600, 600), rng:NextNumber(150, 280), -rng:NextNumber(0, 11000)), 40)
	end
end

-- Launch pad and pen -----------------------------------------------------------------

local function buildLaunchPad()
	local pad = part({
		Name = "LaunchPad",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.2, 30, 30),
		CFrame = CFrame.new(0, 0.6, 20) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Theme.Yellow,
		Material = Enum.Material.SmoothPlastic,
	})
	decor({
		Name = "PadRing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.3, 22, 22),
		CFrame = pad.CFrame,
		Color = Theme.Orange,
		Material = Enum.Material.Neon,
	})
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "ThrowSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.lookAt(Vector3.new(0, 1.4, 20), Vector3.new(0, 1.4, -100))
	spawn.Color = Theme.Pink
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Duration = 0
	spawn.Parent = currentParent

	-- Glass walls keep players on the pad; throws pass straight through.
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
		})
		decor({
			Name = "BarrierRail",
			Size = Vector3.new(w.Size.X + 0.4, 0.8, w.Size.Z + 0.4),
			Position = w.Pos + Vector3.new(0, PEN_HEIGHT / 2, 0),
			Color = Theme.Pink,
			Material = Enum.Material.Neon,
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

	-- Remove the grey Baseplate and SpawnLocation that come with a new
	-- Studio place; the game builds its own ground and pink spawn pad.
	for _, name in { "Baseplate", "SpawnLocation" } do
		local leftover = Workspace:FindFirstChild(name)
		if leftover then
			leftover:Destroy()
		end
	end

	-- Roblox normally only loads parts near each player, which is why the
	-- map seemed to end around 1,000 studs. Everything here is marked
	-- "persistent" so the whole field always loads (about 4,000 simple parts).
	local field = Instance.new("Model")
	field.Name = "ThrowField"
	field.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	currentParent = field
	buildGround()
	buildMarkers()
	buildLaunchPad()

	local scenery = Instance.new("Model")
	scenery.Name = "Scenery"
	scenery.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	currentParent = scenery
	buildScenery()

	currentParent = nil
	field.Parent = Workspace
	scenery.Parent = Workspace
end

return World
