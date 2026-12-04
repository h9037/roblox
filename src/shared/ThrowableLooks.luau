--!strict
-- Makes each throwable look like the real thing (a shoe, an anvil, a UFO...).
-- The thrown part itself stays a simple ball or box so the physics (bouncing,
-- rolling) never changes; the look is extra parts glued onto it that weigh
-- nothing and never collide.
--
-- Server: ThrowableLooks.Dress(ball, item, true)  -- welded, flies with it
-- Shop:   ThrowableLooks.Dress(part, item, false) -- anchored preview, then
--         ThrowableLooks.Place(part, cframe) to turn it

local ThrowableLooks = {}

local Ball, Block, Cyl = Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder
local M = Enum.Material
local C, A, rad = CFrame.new, CFrame.Angles, math.rad
local rgb = Color3.fromRGB
local INK = rgb(25, 25, 30)
local WHITE = rgb(255, 255, 255)

type Ctx = { core: BasePart, weld: boolean, s: number }

local function add(ctx: Ctx, shape: Enum.PartType, size: Vector3, color: Color3, offset: CFrame, material: Enum.Material?, transparency: number?): BasePart
	local p = Instance.new("Part")
	-- Roblox balls are always round, so stretched ones use a sphere mesh.
	local oval = shape == Ball and (size.X ~= size.Y or size.Y ~= size.Z)
	p.Shape = if oval then Block else shape
	p.Size = size
	if oval then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	p.Color = color
	p.Material = material or M.SmoothPlastic
	p.Transparency = transparency or 0
	-- Thrown: solid parts collide too, so no piece of the look can sink into
	-- the ground. They weigh nothing, so the throw's balance is unchanged.
	local solid = ctx.weld and (transparency or 0) < 0.5
	p.CanCollide = solid
	p.CanTouch = solid
	p.CanQuery = false
	p.Massless = true
	if ctx.weld then
		p.CustomPhysicalProperties = ctx.core.CustomPhysicalProperties
		p.CollisionGroup = ctx.core.CollisionGroup
	end
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("Offset", offset)
	p.CFrame = ctx.core.CFrame * offset
	if ctx.weld then
		p.Anchored = false
		-- A Weld with a fixed offset (not a WeldConstraint, which remembers
		-- wherever the parts happen to be and could leave the look feet away).
		local w = Instance.new("Weld")
		w.Part0 = ctx.core
		w.Part1 = p
		w.C0 = offset
		w.Parent = p
	else
		p.Anchored = true
	end
	p.Parent = ctx.core
	return p
end

-- The core's own look: hide it, or squash it into an oval.
local function hideCore(ctx: Ctx)
	ctx.core.Transparency = 1
end

local function ovalCore(ctx: Ctx, scale: Vector3)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = scale
	mesh.Parent = ctx.core
end

-- A thin ring around the core (axis = direction the ring faces).
local function ring(ctx: Ctx, diameter: number, thick: number, color: Color3, rot: CFrame, material: Enum.Material?, transparency: number?)
	return add(ctx, Cyl, Vector3.new(thick, diameter, diameter), color, rot, material, transparency)
end

local function glow(ctx: Ctx, color: Color3, range: number)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = 2
	light.Parent = ctx.core
end

local function fire(ctx: Ctx, color: Color3, second: Color3)
	local f = Instance.new("Fire")
	f.Size = ctx.s * 2
	f.Heat = 6
	f.Color = color
	f.SecondaryColor = second
	f.Parent = ctx.core
end

local function spikes(ctx: Ctx, count: number, len: number, colors: { Color3 })
	for i = 1, count do
		-- Spread directions evenly over the ball (golden-angle spiral).
		local y = 1 - (i - 0.5) / count * 2
		local r = math.sqrt(1 - y * y)
		local a = i * 2.39996
		local dir = Vector3.new(math.cos(a) * r, y, math.sin(a) * r)
		local cf = CFrame.lookAt(Vector3.zero, dir) * C(0, 0, -len / 2)
		add(ctx, Block, Vector3.new(ctx.s * 0.12, ctx.s * 0.12, len), colors[(i % #colors) + 1], cf, M.Neon)
	end
end

local function dots(ctx: Ctx, count: number, size: number, color: Color3, radius: number, material: Enum.Material?, seed: number)
	local rng = Random.new(seed)
	for _ = 1, count do
		local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)).Unit
		add(ctx, Ball, Vector3.one * size, color, C(dir * radius), material)
	end
end

local LOOKS: { [string]: (Ctx) -> () } = {
	Pebble = function(c)
		ovalCore(c, Vector3.new(1, 0.75, 1.1))
		add(c, Ball, Vector3.new(c.s * 0.5, c.s * 0.3, c.s * 0.5), rgb(170, 170, 165), C(c.s * 0.2, c.s * 0.15, 0), M.Slate)
	end,
	TennisBall = function(c)
		c.core.Material = M.Fabric
		ring(c, c.s * 1.02, c.s * 0.06, WHITE, A(0, 0, rad(90)) * A(rad(30), 0, 0))
		ring(c, c.s * 1.02, c.s * 0.06, WHITE, A(0, rad(90), 0) * A(rad(-30), 0, 0))
	end,
	Apple = function(c)
		ovalCore(c, Vector3.new(1.05, 0.95, 1.05))
		add(c, Block, Vector3.new(c.s * 0.08, c.s * 0.35, c.s * 0.08), rgb(100, 65, 35), C(0, c.s * 0.55, 0) * A(0, 0, rad(10)), M.Wood)
		add(c, Ball, Vector3.new(c.s * 0.35, c.s * 0.06, c.s * 0.18), rgb(80, 180, 60), C(c.s * 0.15, c.s * 0.6, 0) * A(0, 0, rad(-25)))
		add(c, Ball, Vector3.one * c.s * 0.15, rgb(255, 150, 150), C(-c.s * 0.25, c.s * 0.25, -c.s * 0.35), M.SmoothPlastic, 0.3)
	end,
	OldShoe = function(c)
		hideCore(c)
		local s = c.s
		add(c, Block, Vector3.new(s * 0.7, s * 0.18, s * 1.5), rgb(40, 35, 30), C(0, -s * 0.35, 0)) -- sole
		add(c, Ball, Vector3.new(s * 0.7, s * 0.6, s * 0.8), rgb(130, 85, 50), C(0, -s * 0.1, -s * 0.3), M.Fabric) -- toe
		add(c, Block, Vector3.new(s * 0.68, s * 0.75, s * 0.75), rgb(130, 85, 50), C(0, s * 0.05, s * 0.35), M.Fabric) -- heel
		add(c, Block, Vector3.new(s * 0.5, s * 0.08, s * 0.5), rgb(60, 40, 25), C(0, s * 0.43, s * 0.4)) -- opening
		for i = 0, 2 do
			add(c, Block, Vector3.new(s * 0.45, s * 0.05, s * 0.06), WHITE, C(0, s * 0.18 + i * 0.04, -s * 0.05 - i * s * 0.13) * A(rad(-25), 0, 0))
		end
	end,
	Brick = function(c)
		hideCore(c)
		local s = c.s
		add(c, Block, Vector3.new(s * 0.75, s * 0.55, s * 1.3), rgb(175, 80, 50), C(), M.Brick)
		for _, z in { -0.35, 0, 0.35 } do
			add(c, Cyl, Vector3.new(s * 0.04, s * 0.22, s * 0.22), rgb(120, 55, 35), C(0, s * 0.27, z * s) * A(0, 0, rad(90)))
		end
	end,
	Coconut = function(c)
		c.core.Material = M.Fabric
		ovalCore(c, Vector3.new(1, 1.08, 1))
		for i = 0, 2 do
			local a = rad(i * 120)
			add(c, Ball, Vector3.one * c.s * 0.14, rgb(50, 30, 20), C(math.cos(a) * c.s * 0.13, c.s * 0.5, math.sin(a) * c.s * 0.13))
		end
	end,
	Watermelon = function(c)
		ovalCore(c, Vector3.new(0.9, 0.85, 1.25))
		for _, z in { -0.4, -0.13, 0.13, 0.4 } do
			local d = c.s * (0.9 - math.abs(z) * 0.9)
			add(c, Cyl, Vector3.new(c.s * 0.07, d * 1.0, d * 0.95), rgb(30, 90, 35), C(0, 0, z * c.s) * A(0, rad(90), 0))
		end
	end,
	Pumpkin = function(c)
		hideCore(c)
		local s = c.s
		for i = 0, 5 do
			local a = rad(i * 60)
			add(c, Ball, Vector3.new(s * 0.45, s * 0.75, s * 0.7), rgb(245, 140, 30), C(math.cos(a) * s * 0.22, 0, math.sin(a) * s * 0.22) * A(0, -a, 0))
		end
		add(c, Block, Vector3.new(s * 0.12, s * 0.3, s * 0.12), rgb(70, 110, 40), C(0, s * 0.45, 0) * A(0, 0, rad(12)), M.Wood)
	end,
	BowlingBall = function(c)
		c.core.Reflectance = 0.2
		for i, off in { Vector3.new(-0.15, 0.3, -0.35), Vector3.new(0.15, 0.3, -0.35), Vector3.new(0, 0.05, -0.47) } do
			add(c, Ball, Vector3.one * c.s * (if i == 3 then 0.17 else 0.13), INK, C(off * c.s))
		end
	end,
	Toaster = function(c)
		local s = c.s
		hideCore(c)
		add(c, Block, Vector3.new(s * 0.65, s * 0.7, s * 1.05), rgb(205, 210, 220), C(), M.Metal)
		add(c, Block, Vector3.new(s * 0.67, s * 0.08, s * 1.07), INK, C(0, -s * 0.33, 0))
		for _, x in { -0.14, 0.14 } do
			add(c, Block, Vector3.new(s * 0.12, s * 0.02, s * 0.7), INK, C(x * s, s * 0.35, 0))
			add(c, Block, Vector3.new(s * 0.08, s * 0.35, s * 0.6), rgb(220, 170, 100), C(x * s, s * 0.4, 0)) -- toast
		end
		add(c, Block, Vector3.new(s * 0.1, s * 0.08, s * 0.2), INK, C(s * 0.36, s * 0.1, 0)) -- lever
	end,
	Anvil = function(c)
		local s = c.s
		hideCore(c)
		local dark = rgb(55, 55, 62)
		add(c, Block, Vector3.new(s * 0.6, s * 0.2, s * 0.8), dark, C(0, -s * 0.38, 0), M.Metal)
		add(c, Block, Vector3.new(s * 0.32, s * 0.35, s * 0.45), dark, C(0, -s * 0.12, 0), M.Metal)
		add(c, Block, Vector3.new(s * 0.5, s * 0.25, s * 0.95), dark, C(0, s * 0.15, 0.05 * s), M.Metal)
		add(c, Block, Vector3.new(s * 0.32, s * 0.18, s * 0.45), dark, C(0, s * 0.17, -s * 0.6) * A(rad(-12), 0, 0), M.Metal) -- horn
	end,
	TreasureChest = function(c)
		local s = c.s
		hideCore(c)
		local wood, gold = rgb(150, 95, 45), rgb(250, 200, 50)
		add(c, Block, Vector3.new(s * 1.1, s * 0.55, s * 0.75), wood, C(0, -s * 0.15, 0), M.Wood)
		add(c, Cyl, Vector3.new(s * 1.1, s * 0.75, s * 0.75), wood, C(0, s * 0.12, 0), M.Wood) -- rounded lid
		for _, x in { -0.4, 0.4 } do
			add(c, Block, Vector3.new(s * 0.1, s * 0.6, s * 0.78), gold, C(x * s, -s * 0.15, 0), M.Metal)
			add(c, Cyl, Vector3.new(s * 0.1, s * 0.78, s * 0.78), gold, C(x * s, s * 0.12, 0), M.Metal)
		end
		add(c, Block, Vector3.new(s * 0.18, s * 0.2, s * 0.06), gold, C(0, 0, -s * 0.4), M.Metal) -- lock
	end,
	DiscoBall = function(c)
		c.core.Reflectance = 0.4
		local colors = { rgb(255, 80, 180), rgb(80, 200, 255), rgb(255, 230, 80), rgb(120, 255, 120) }
		local rng = Random.new(7)
		for i = 1, 18 do
			local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)).Unit
			add(c, Block, Vector3.new(c.s * 0.14, c.s * 0.14, c.s * 0.03), colors[(i % 4) + 1], CFrame.lookAt(dir * c.s * 0.5, dir * c.s), M.Neon)
		end
		add(c, Cyl, Vector3.new(c.s * 0.15, c.s * 0.15, c.s * 0.15), rgb(180, 180, 190), C(0, c.s * 0.55, 0) * A(0, 0, rad(90)), M.Metal)
	end,
	GoldenDuck = function(c)
		local s = c.s
		hideCore(c)
		local gold = rgb(245, 195, 40)
		add(c, Ball, Vector3.new(s * 0.75, s * 0.6, s * 1), gold, C(0, -s * 0.12, s * 0.05), M.Foil)
		add(c, Ball, Vector3.one * s * 0.5, gold, C(0, s * 0.3, -s * 0.3), M.Foil)
		add(c, Ball, Vector3.new(s * 0.3, s * 0.1, s * 0.25), rgb(255, 130, 30), C(0, s * 0.25, -s * 0.6))
		add(c, Block, Vector3.new(s * 0.1, s * 0.25, s * 0.2), gold, C(0, s * 0.05, s * 0.5) * A(rad(-30), 0, 0), M.Foil) -- tail
		for _, x in { -0.12, 0.12 } do
			add(c, Ball, Vector3.one * s * 0.09, INK, C(x * s, s * 0.38, -s * 0.5))
		end
	end,
	Meteor = function(c)
		c.core.Color = rgb(70, 55, 50)
		c.core.Material = M.Basalt
		dots(c, 8, c.s * 0.28, rgb(255, 120, 30), c.s * 0.42, M.Neon, 3)
		fire(c, rgb(255, 140, 40), rgb(255, 50, 20))
	end,
	MiniMoon = function(c)
		dots(c, 7, c.s * 0.3, rgb(180, 180, 190), c.s * 0.4, M.Slate, 11)
	end,
	FrozenFish = function(c)
		local s = c.s
		c.core.Transparency = 0.45
		c.core.Color = rgb(170, 225, 255)
		add(c, Ball, Vector3.new(s * 0.3, s * 0.4, s * 0.75), rgb(255, 140, 60), C(0, 0, -s * 0.05)) -- fish inside
		add(c, Block, Vector3.new(s * 0.05, s * 0.35, s * 0.25), rgb(255, 140, 60), C(0, 0, s * 0.38) * A(rad(45), 0, 0))
		for _, x in { -0.13, 0.13 } do
			add(c, Ball, Vector3.one * s * 0.07, INK, C(x * s, s * 0.06, -s * 0.3))
		end
	end,
	IceBlock = function(c)
		c.core.Transparency = 0.3
		add(c, Block, Vector3.new(c.s * 0.05, c.s * 0.6, c.s * 0.05), WHITE, C(-c.s * 0.3, c.s * 0.1, -c.s * 0.51) * A(0, 0, rad(30)), M.Neon, 0.3)
		add(c, Block, Vector3.new(c.s * 0.04, c.s * 0.3, c.s * 0.04), WHITE, C(-c.s * 0.15, c.s * 0.25, -c.s * 0.51) * A(0, 0, rad(30)), M.Neon, 0.4)
	end,
	Anchor = function(c)
		local s = c.s
		hideCore(c)
		local metal = rgb(80, 85, 100)
		add(c, Block, Vector3.new(s * 0.14, s * 0.85, s * 0.14), metal, C(0, s * 0.02, 0), M.Metal) -- shaft
		ring(c, s * 0.32, s * 0.08, metal, C(0, s * 0.55, 0) * A(0, rad(90), 0), M.Metal) -- ring on top
		add(c, Block, Vector3.new(s * 0.6, s * 0.1, s * 0.12), metal, C(0, s * 0.3, 0), M.Metal) -- crossbar
		for _, side in { -1, 1 } do
			add(c, Block, Vector3.new(s * 0.45, s * 0.12, s * 0.14), metal, C(side * s * 0.2, -s * 0.38, 0) * A(0, 0, rad(side * 30)), M.Metal)
			add(c, Block, Vector3.new(s * 0.14, s * 0.25, s * 0.16), metal, C(side * s * 0.42, -s * 0.22, 0) * A(0, 0, rad(side * -20)), M.Metal)
		end
	end,
	GiantPearl = function(c)
		c.core.Reflectance = 0.35
		add(c, Ball, Vector3.one * c.s * 0.25, WHITE, C(-c.s * 0.2, c.s * 0.25, -c.s * 0.3), M.Neon, 0.4)
	end,
	LavaRock = function(c)
		c.core.Color = rgb(45, 35, 35)
		c.core.Material = M.Basalt
		local rng = Random.new(5)
		for _ = 1, 7 do
			local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)).Unit
			add(c, Block, Vector3.new(c.s * 0.06, c.s * 0.06, c.s * 0.45), rgb(255, 100, 20), CFrame.lookAt(dir * c.s * 0.48, dir * c.s) * A(0, rad(90), 0), M.Neon)
		end
		fire(c, rgb(255, 120, 30), rgb(200, 30, 10))
	end,
	DragonEgg = function(c)
		ovalCore(c, Vector3.new(0.85, 1.15, 0.85))
		dots(c, 12, c.s * 0.18, rgb(255, 200, 70), c.s * 0.42, M.Neon, 9)
	end,
	GiantGumball = function(c)
		c.core.Reflectance = 0.15
		add(c, Ball, Vector3.one * c.s * 0.22, WHITE, C(-c.s * 0.22, c.s * 0.25, -c.s * 0.3), M.Neon, 0.3)
	end,
	BirthdayCake = function(c)
		local s = c.s
		hideCore(c)
		add(c, Cyl, Vector3.new(s * 0.55, s, s), rgb(255, 190, 215), C(0, -s * 0.2, 0) * A(0, 0, rad(90))) -- cake
		add(c, Cyl, Vector3.new(s * 0.12, s * 1.04, s * 1.04), WHITE, C(0, s * 0.1, 0) * A(0, 0, rad(90))) -- frosting
		for i = 0, 4 do
			local a = rad(i * 72)
			add(c, Block, Vector3.new(s * 0.06, s * 0.3, s * 0.06), rgb(120, 200, 255), C(math.cos(a) * s * 0.3, s * 0.3, math.sin(a) * s * 0.3))
			add(c, Ball, Vector3.new(s * 0.08, s * 0.12, s * 0.08), rgb(255, 200, 50), C(math.cos(a) * s * 0.3, s * 0.5, math.sin(a) * s * 0.3), M.Neon)
		end
	end,
	RainbowOrb = function(c)
		local colors = { rgb(255, 70, 70), rgb(255, 170, 40), rgb(255, 240, 60), rgb(80, 220, 90), rgb(70, 160, 255) }
		for i, col in colors do
			ring(c, c.s * (1.15 + i * 0.08), c.s * 0.05, col, A(rad(i * 36), 0, rad(90)), M.Neon)
		end
	end,
	ThunderCloud = function(c)
		local s = c.s
		hideCore(c)
		local grey = rgb(95, 100, 120)
		for _, p in { Vector3.new(0, 0.1, 0), Vector3.new(-0.32, 0, 0.05), Vector3.new(0.32, 0, -0.05), Vector3.new(0, 0, 0.3), Vector3.new(0, 0, -0.3) } do
			add(c, Ball, Vector3.one * s * 0.6, grey, C(p * s))
		end
		add(c, Block, Vector3.new(s * 0.1, s * 0.35, s * 0.06), rgb(255, 230, 60), C(0, -s * 0.35, -s * 0.1) * A(0, 0, rad(20)), M.Neon)
		add(c, Block, Vector3.new(s * 0.1, s * 0.35, s * 0.06), rgb(255, 230, 60), C(s * 0.06, -s * 0.6, -s * 0.1) * A(0, 0, rad(-25)), M.Neon)
	end,
	Satellite = function(c)
		local s = c.s
		hideCore(c)
		add(c, Block, Vector3.new(s * 0.45, s * 0.45, s * 0.6), rgb(220, 190, 90), C(), M.Foil)
		for _, side in { -1, 1 } do
			add(c, Block, Vector3.new(s * 0.04, s * 0.04, s * 0.2), rgb(180, 180, 190), C(side * s * 0.3, 0, 0) * A(0, rad(90), 0), M.Metal)
			add(c, Block, Vector3.new(s * 0.6, s * 0.03, s * 0.35), rgb(40, 80, 200), C(side * s * 0.65, 0, 0), M.Glass)
		end
		add(c, Cyl, Vector3.new(s * 0.05, s * 0.4, s * 0.4), rgb(230, 230, 235), C(0, s * 0.35, 0) * A(0, 0, rad(90)), M.Metal) -- dish
	end,
	UFO = function(c)
		local s = c.s
		hideCore(c)
		add(c, Ball, Vector3.new(s * 1.3, s * 0.3, s * 1.3), rgb(190, 195, 210), C(), M.Metal) -- saucer
		add(c, Ball, Vector3.one * s * 0.5, rgb(120, 255, 140), C(0, s * 0.15, 0), M.Glass, 0.3) -- dome
		for i = 0, 7 do
			local a = rad(i * 45)
			add(c, Ball, Vector3.one * s * 0.1, if i % 2 == 0 then rgb(255, 230, 60) else rgb(255, 80, 180), C(math.cos(a) * s * 0.55, 0, math.sin(a) * s * 0.55), M.Neon)
		end
	end,
	BlackHole = function(c)
		c.core.Color = rgb(5, 5, 10)
		c.core.Material = M.SmoothPlastic
		ring(c, c.s * 1.7, c.s * 0.04, rgb(255, 140, 40), A(rad(15), 0, rad(90)), M.Neon)
		ring(c, c.s * 1.4, c.s * 0.05, rgb(170, 80, 255), A(rad(15), 0, rad(90)), M.Neon, 0.2)
	end,
	MiniSun = function(c)
		ring(c, c.s * 1.25, c.s * 0.05, rgb(255, 140, 30), A(0, 0, rad(90)), M.Neon, 0.3)
		spikes(c, 14, c.s * 0.35, { rgb(255, 170, 30), rgb(255, 230, 80) })
		glow(c, rgb(255, 200, 80), 20)
	end,
	Asteroid = function(c)
		ovalCore(c, Vector3.new(1.15, 0.85, 1))
		dots(c, 6, c.s * 0.3, rgb(95, 90, 90), c.s * 0.38, M.Slate, 13)
	end,
	Comet = function(c)
		dots(c, 5, c.s * 0.3, rgb(220, 245, 255), c.s * 0.35, M.Ice, 17)
		local sp = Instance.new("Sparkles")
		sp.SparkleColor = rgb(150, 230, 255)
		sp.Parent = c.core
		glow(c, rgb(150, 230, 255), 16)
	end,
	AlienPod = function(c)
		c.core.Transparency = 0.35
		ovalCore(c, Vector3.new(0.85, 1.15, 0.85))
		add(c, Ball, Vector3.one * c.s * 0.45, rgb(80, 220, 90), C(0, -c.s * 0.05, 0)) -- alien inside
		for _, x in { -0.09, 0.09 } do
			add(c, Ball, Vector3.new(c.s * 0.1, c.s * 0.14, c.s * 0.06), INK, C(x * c.s, 0, -c.s * 0.22))
		end
	end,
	Supernova = function(c)
		spikes(c, 20, c.s * 0.55, { rgb(255, 120, 220), rgb(255, 230, 120), WHITE })
		glow(c, rgb(255, 150, 220), 22)
	end,
	GalaxyOrb = function(c)
		ring(c, c.s * 1.5, c.s * 0.04, rgb(80, 200, 255), A(rad(20), 0, rad(90)), M.Neon, 0.2)
		ring(c, c.s * 1.25, c.s * 0.04, rgb(255, 120, 220), A(rad(-25), rad(30), rad(90)), M.Neon, 0.2)
		dots(c, 10, c.s * 0.08, WHITE, c.s * 0.52, M.Neon, 23)
	end,
	BigBang = function(c)
		spikes(c, 28, c.s * 0.7, { rgb(255, 80, 80), rgb(255, 200, 60), rgb(80, 200, 255), rgb(200, 100, 255), WHITE })
		glow(c, WHITE, 26)
	end,
}

-- Add the look to a throwable's part. weld = true when it will move with
-- physics (thrown); false for an anchored preview.
function ThrowableLooks.Dress(core: BasePart, item: { Id: string, Size: number }, weld: boolean)
	local look = LOOKS[item.Id]
	if look then
		look({ core = core, weld = weld, s = item.Size })
	end
end

-- Move an anchored (preview) throwable and its look together.
function ThrowableLooks.Place(core: BasePart, cf: CFrame)
	core.CFrame = cf
	for _, p in core:GetChildren() do
		if p:IsA("BasePart") then
			local offset = p:GetAttribute("Offset") :: CFrame?
			p.CFrame = cf * (offset or CFrame.new())
		end
	end
end

return ThrowableLooks
