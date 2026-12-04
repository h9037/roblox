--!strict
-- Every egg and pet in the game, plus the code that builds a pet's 3D model.
-- Pets boost the coins you earn; equipped pets follow you around.
-- To add a pet: add it to Pets.List, then put its Id in an egg's Odds.
-- Odds in each egg should add up to 100 (they're percentages).

local Pets = {}

export type PetDef = {
	Id: string,
	Name: string,
	Rarity: string,
	Boost: number, -- 0.25 = +25% coins while equipped
	Color: Color3,
	Accent: Color3,
	Ears: string, -- "cat", "dog", "bunny", "horn", "fin", "antenna", "none"
	Size: number,
}

export type EggDef = {
	Id: string,
	Name: string,
	Price: number,
	Color: Color3,
	Spots: Color3,
	Odds: { { Pet: string, Chance: number } },
}

local rgb = Color3.fromRGB

Pets.Rarities = {
	Common = { Color = rgb(190, 200, 210), Order = 1 },
	Rare = { Color = rgb(70, 170, 255), Order = 2 },
	Epic = { Color = rgb(170, 90, 255), Order = 3 },
	Legendary = { Color = rgb(255, 200, 40), Order = 4 },
}

Pets.List = {
	-- Basic Egg
	{ Id = "Puppy", Name = "Puppy", Rarity = "Common", Boost = 0.1, Color = rgb(200, 150, 100), Accent = rgb(120, 80, 50), Ears = "dog", Size = 2 },
	{ Id = "Kitty", Name = "Kitty", Rarity = "Common", Boost = 0.15, Color = rgb(255, 170, 80), Accent = rgb(255, 230, 200), Ears = "cat", Size = 2 },
	{ Id = "Bunny", Name = "Bunny", Rarity = "Rare", Boost = 0.25, Color = rgb(250, 250, 255), Accent = rgb(255, 170, 200), Ears = "bunny", Size = 2 },
	{ Id = "GoldPup", Name = "Golden Pup", Rarity = "Epic", Boost = 0.5, Color = rgb(255, 205, 60), Accent = rgb(200, 140, 20), Ears = "dog", Size = 2.2 },
	-- Farm Egg
	{ Id = "Chick", Name = "Chick", Rarity = "Common", Boost = 0.3, Color = rgb(255, 235, 90), Accent = rgb(255, 140, 30), Ears = "none", Size = 1.8 },
	{ Id = "Piggy", Name = "Piggy", Rarity = "Common", Boost = 0.4, Color = rgb(255, 170, 190), Accent = rgb(230, 110, 140), Ears = "cat", Size = 2.2 },
	{ Id = "Cow", Name = "Cow", Rarity = "Rare", Boost = 0.65, Color = rgb(250, 250, 250), Accent = rgb(40, 40, 40), Ears = "horn", Size = 2.4 },
	{ Id = "Unicorn", Name = "Unicorn", Rarity = "Legendary", Boost = 1.5, Color = rgb(255, 240, 255), Accent = rgb(200, 120, 255), Ears = "horn", Size = 2.5 },
	-- Ocean Egg
	{ Id = "Fishy", Name = "Fishy", Rarity = "Common", Boost = 0.8, Color = rgb(80, 180, 255), Accent = rgb(255, 160, 60), Ears = "fin", Size = 2 },
	{ Id = "Turtle", Name = "Turtle", Rarity = "Common", Boost = 1.1, Color = rgb(90, 190, 110), Accent = rgb(140, 100, 60), Ears = "none", Size = 2.3 },
	{ Id = "Shark", Name = "Shark", Rarity = "Rare", Boost = 1.8, Color = rgb(120, 140, 170), Accent = rgb(240, 240, 250), Ears = "fin", Size = 2.5 },
	{ Id = "Kraken", Name = "Kraken", Rarity = "Legendary", Boost = 4, Color = rgb(170, 60, 200), Accent = rgb(255, 120, 200), Ears = "antenna", Size = 2.8 },
	-- Galaxy Egg
	{ Id = "Alien", Name = "Alien", Rarity = "Common", Boost = 2.5, Color = rgb(120, 240, 120), Accent = rgb(40, 120, 60), Ears = "antenna", Size = 2.2 },
	{ Id = "Robot", Name = "Robot", Rarity = "Rare", Boost = 3.5, Color = rgb(190, 200, 215), Accent = rgb(60, 200, 255), Ears = "antenna", Size = 2.4 },
	{ Id = "StarDragon", Name = "Star Dragon", Rarity = "Epic", Boost = 6, Color = rgb(60, 60, 150), Accent = rgb(255, 220, 80), Ears = "horn", Size = 2.8 },
	{ Id = "CosmicCat", Name = "Cosmic Cat", Rarity = "Legendary", Boost = 12, Color = rgb(30, 20, 60), Accent = rgb(255, 80, 220), Ears = "cat", Size = 2.6 },
} :: { PetDef }

Pets.Eggs = {
	{
		Id = "Basic", Name = "Basic Egg", Price = 500, Color = rgb(250, 245, 230), Spots = rgb(140, 200, 255),
		Odds = { { Pet = "Puppy", Chance = 60 }, { Pet = "Kitty", Chance = 30 }, { Pet = "Bunny", Chance = 9 }, { Pet = "GoldPup", Chance = 1 } },
	},
	{
		Id = "Farm", Name = "Farm Egg", Price = 25000, Color = rgb(255, 230, 150), Spots = rgb(140, 200, 90),
		Odds = { { Pet = "Chick", Chance = 55 }, { Pet = "Piggy", Chance = 30 }, { Pet = "Cow", Chance = 12 }, { Pet = "Unicorn", Chance = 3 } },
	},
	{
		Id = "Ocean", Name = "Ocean Egg", Price = 600000, Color = rgb(120, 200, 255), Spots = rgb(255, 255, 255),
		Odds = { { Pet = "Fishy", Chance = 55 }, { Pet = "Turtle", Chance = 30 }, { Pet = "Shark", Chance = 12 }, { Pet = "Kraken", Chance = 3 } },
	},
	{
		Id = "Galaxy", Name = "Galaxy Egg", Price = 15000000, Color = rgb(60, 40, 120), Spots = rgb(255, 220, 90),
		Odds = { { Pet = "Alien", Chance = 55 }, { Pet = "Robot", Chance = 30 }, { Pet = "StarDragon", Chance = 12 }, { Pet = "CosmicCat", Chance = 3 } },
	},
} :: { EggDef }

Pets.BaseSlots = 3 -- pets you can have out at once
Pets.ExtraSlotsFromPass = 2 -- more slots with the Extra Pet Slots pass
Pets.MaxStorage = 60 -- pets you can own in total

local byId: { [string]: PetDef } = {}
for _, p in Pets.List do
	byId[p.Id] = p
end

function Pets.Get(id: string): PetDef?
	return byId[id]
end

function Pets.GetEgg(id: string): EggDef?
	for _, e in Pets.Eggs do
		if e.Id == id then
			return e
		end
	end
	return nil
end

-- Pick a random pet from an egg using its odds.
-- luck: 0.3 = rare/epic/legendary pets are 30% more likely.
function Pets.Roll(egg: EggDef, rng: Random, luck: number?): string
	local function weight(o: { Pet: string, Chance: number }): number
		local def = Pets.Get(o.Pet)
		local rare = def ~= nil and def.Rarity ~= "Common"
		return if rare then o.Chance * (1 + (luck or 0)) else o.Chance
	end
	local total = 0
	for _, o in egg.Odds do
		total += weight(o)
	end
	local r = rng:NextNumber() * total
	for _, o in egg.Odds do
		r -= weight(o)
		if r <= 0 then
			return o.Pet
		end
	end
	return egg.Odds[1].Pet
end

-- 3D models -----------------------------------------------------------------------
-- Pets are built from a few simple parts: a round body, eyes, and ears/horns/
-- fins depending on the type. Returns an anchored, non-colliding Model.

local function piece(model: Model, shape: Enum.PartType, size: Vector3, color: Color3, offset: CFrame, material: Enum.Material?): BasePart
	local p = Instance.new("Part")
	-- Roblox balls are always round, so stretched ones use a sphere mesh.
	local oval = shape == Enum.PartType.Ball and (size.X ~= size.Y or size.Y ~= size.Z)
	p.Shape = if oval then Enum.PartType.Block else shape
	p.Size = size
	if oval then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p:SetAttribute("Offset", offset)
	p.CFrame = offset
	p.Parent = model
	return p
end

-- Each pet gets a body plan; the rest (colors, ears, size) comes from its entry above.
local BODY: { [string]: string } = {
	Puppy = "quad", Kitty = "quad", Bunny = "quad", GoldPup = "quad",
	Chick = "bird", Piggy = "quad", Cow = "quad", Unicorn = "quad",
	Fishy = "fish", Turtle = "turtle", Shark = "fish", Kraken = "octopus",
	Alien = "biped", Robot = "robot", StarDragon = "dragon", CosmicCat = "quad",
}

local INK = Color3.fromRGB(25, 25, 35)

-- Two shiny eyes on the front of a head (head center `h`, radius `r`).
local function eyes(model: Model, h: CFrame, r: number, color: Color3?)
	for _, side in { -1, 1 } do
		piece(model, Enum.PartType.Ball, Vector3.one * r * 0.42, color or INK, h * CFrame.new(side * r * 0.38, r * 0.12, -r * 0.8))
		piece(model, Enum.PartType.Ball, Vector3.one * r * 0.14, Color3.new(1, 1, 1), h * CFrame.new(side * r * 0.38 + r * 0.08, r * 0.24, -r * 0.98), Enum.Material.Neon)
	end
end

-- Ears, horns, fins or antennae on top of a head.
local function headTop(model: Model, def: PetDef, h: CFrame, r: number)
	local Ball, Block = Enum.PartType.Ball, Enum.PartType.Block
	if def.Ears == "cat" then
		for _, side in { -1, 1 } do
			piece(model, Block, Vector3.new(r * 0.5, r * 0.5, r * 0.2), def.Accent, h * CFrame.new(side * r * 0.55, r * 0.8, 0) * CFrame.Angles(0, 0, math.rad(45)))
		end
	elseif def.Ears == "dog" then
		for _, side in { -1, 1 } do
			piece(model, Ball, Vector3.new(r * 0.35, r * 0.9, r * 0.5), def.Accent, h * CFrame.new(side * r * 0.95, r * 0.05, 0) * CFrame.Angles(0, 0, math.rad(side * 15)))
		end
	elseif def.Ears == "bunny" then
		for _, side in { -1, 1 } do
			piece(model, Ball, Vector3.new(r * 0.35, r * 1.4, r * 0.3), def.Color, h * CFrame.new(side * r * 0.35, r * 1.35, 0))
			piece(model, Ball, Vector3.new(r * 0.18, r * 1, r * 0.1), def.Accent, h * CFrame.new(side * r * 0.35, r * 1.35, -r * 0.12))
		end
	elseif def.Ears == "horn" then
		piece(model, Block, Vector3.new(r * 0.22, r * 0.9, r * 0.22), def.Accent, h * CFrame.new(0, r * 1.15, -r * 0.3) * CFrame.Angles(math.rad(-20), 0, 0), Enum.Material.Neon)
	elseif def.Ears == "antenna" then
		for _, side in { -1, 1 } do
			piece(model, Block, Vector3.new(r * 0.1, r * 0.8, r * 0.1), def.Accent, h * CFrame.new(side * r * 0.35, r * 1.2, 0))
			piece(model, Ball, Vector3.one * r * 0.3, def.Accent, h * CFrame.new(side * r * 0.35, r * 1.65, 0), Enum.Material.Neon)
		end
	end
end

local function quad(model: Model, def: PetDef, s: number, wings: boolean): BasePart
	local Ball, Block = Enum.PartType.Ball, Enum.PartType.Block
	local body = piece(model, Ball, Vector3.new(s * 0.8, s * 0.7, s * 1.15), def.Color, CFrame.new(0, 0, s * 0.15))
	piece(model, Ball, Vector3.new(s * 0.6, s * 0.45, s * 0.8), def.Accent, CFrame.new(0, -s * 0.12, s * 0.1)) -- belly
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			piece(model, Ball, Vector3.new(s * 0.24, s * 0.4, s * 0.24), def.Color, CFrame.new(x * s * 0.24, -s * 0.36, s * 0.15 + z * s * 0.33))
		end
	end
	piece(model, Ball, Vector3.new(s * 0.16, s * 0.16, s * 0.5), def.Accent, CFrame.new(0, s * 0.18, s * 0.75) * CFrame.Angles(math.rad(-35), 0, 0)) -- tail
	local r = s * 0.42
	local head = CFrame.new(0, s * 0.38, -s * 0.48)
	piece(model, Ball, Vector3.one * r * 2, def.Color, head)
	piece(model, Ball, Vector3.new(r * 1.1, r * 0.75, r * 0.7), def.Accent, head * CFrame.new(0, -r * 0.35, -r * 0.65)) -- muzzle
	piece(model, Ball, Vector3.one * r * 0.28, INK, head * CFrame.new(0, -r * 0.15, -r * 1.02)) -- nose
	eyes(model, head, r)
	headTop(model, def, head, r)
	if wings then
		for _, side in { -1, 1 } do
			piece(model, Block, Vector3.new(s * 0.9, s * 0.06, s * 0.6), def.Accent, CFrame.new(side * s * 0.6, s * 0.4, s * 0.1) * CFrame.Angles(0, 0, math.rad(side * 30)), Enum.Material.Neon)
		end
	end
	return body
end

local function bird(model: Model, def: PetDef, s: number): BasePart
	local Ball, Block = Enum.PartType.Ball, Enum.PartType.Block
	local body = piece(model, Ball, Vector3.new(s * 0.8, s * 0.75, s * 0.85), def.Color, CFrame.new())
	local r = s * 0.32
	local head = CFrame.new(0, s * 0.5, -s * 0.15)
	piece(model, Ball, Vector3.one * r * 2, def.Color, head)
	piece(model, Block, Vector3.new(r * 0.5, r * 0.3, r * 0.6), def.Accent, head * CFrame.new(0, -r * 0.1, -r * 1.05)) -- beak
	eyes(model, head, r)
	for _, side in { -1, 1 } do
		piece(model, Ball, Vector3.new(s * 0.15, s * 0.45, s * 0.5), def.Color, CFrame.new(side * s * 0.42, s * 0.05, 0) * CFrame.Angles(0, 0, math.rad(side * 20))) -- wings
		piece(model, Block, Vector3.new(s * 0.06, s * 0.3, s * 0.06), def.Accent, CFrame.new(side * s * 0.15, -s * 0.5, 0)) -- legs
	end
	return body
end

local function fish(model: Model, def: PetDef, s: number): BasePart
	local Ball, Block = Enum.PartType.Ball, Enum.PartType.Block
	local body = piece(model, Ball, Vector3.new(s * 0.65, s * 0.8, s * 1.4), def.Color, CFrame.new())
	piece(model, Ball, Vector3.new(s * 0.5, s * 0.4, s * 1.1), def.Accent, CFrame.new(0, -s * 0.2, -s * 0.05)) -- belly
	piece(model, Block, Vector3.new(s * 0.08, s * 0.75, s * 0.45), def.Accent, CFrame.new(0, 0, s * 0.8) * CFrame.Angles(math.rad(45), 0, 0)) -- tail
	piece(model, Block, Vector3.new(s * 0.08, s * 0.45, s * 0.5), def.Accent, CFrame.new(0, s * 0.45, 0) * CFrame.Angles(math.rad(25), 0, 0)) -- top fin
	for _, side in { -1, 1 } do
		piece(model, Block, Vector3.new(s * 0.3, s * 0.06, s * 0.25), def.Accent, CFrame.new(side * s * 0.35, -s * 0.15, -s * 0.15) * CFrame.Angles(0, 0, math.rad(side * -25)))
		piece(model, Ball, Vector3.one * s * 0.2, INK, CFrame.new(side * s * 0.27, s * 0.12, -s * 0.45))
		piece(model, Ball, Vector3.one * s * 0.07, Color3.new(1, 1, 1), CFrame.new(side * s * 0.34, s * 0.16, -s * 0.48), Enum.Material.Neon)
	end
	return body
end

local function turtle(model: Model, def: PetDef, s: number): BasePart
	local Ball = Enum.PartType.Ball
	local body = piece(model, Ball, Vector3.new(s * 1.05, s * 0.6, s * 1.2), def.Accent, CFrame.new(0, s * 0.05, 0)) -- shell
	piece(model, Ball, Vector3.new(s * 1.1, s * 0.25, s * 1.25), def.Color, CFrame.new(0, -s * 0.18, 0)) -- underside
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			piece(model, Ball, Vector3.new(s * 0.3, s * 0.18, s * 0.4), def.Color, CFrame.new(x * s * 0.5, -s * 0.22, z * s * 0.4))
		end
	end
	local r = s * 0.25
	local head = CFrame.new(0, s * 0.02, -s * 0.72)
	piece(model, Ball, Vector3.one * r * 2, def.Color, head)
	eyes(model, head, r)
	return body
end

local function octopus(model: Model, def: PetDef, s: number): BasePart
	local Ball, Block = Enum.PartType.Ball, Enum.PartType.Block
	local r = s * 0.5
	local head = CFrame.new(0, s * 0.25, 0)
	local body = piece(model, Ball, Vector3.new(r * 2, r * 2.3, r * 2), def.Color, head)
	eyes(model, head, r)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		piece(model, Block, Vector3.new(s * 0.16, s * 0.7, s * 0.16), if i % 2 == 0 then def.Color else def.Accent,
			CFrame.new(math.cos(a) * s * 0.35, -s * 0.4, math.sin(a) * s * 0.35) * CFrame.Angles(math.sin(a) * 0.5, 0, -math.cos(a) * 0.5))
	end
	headTop(model, def, head, r)
	return body
end

local function biped(model: Model, def: PetDef, s: number, blocky: boolean): BasePart
	local Ball, Block = Enum.PartType.Ball, Enum.PartType.Block
	local shape = if blocky then Block else Ball
	local body = piece(model, shape, Vector3.new(s * 0.6, s * 0.7, s * 0.5), def.Color, CFrame.new(0, -s * 0.05, 0), if blocky then Enum.Material.Metal else nil)
	piece(model, shape, Vector3.new(s * 0.35, s * 0.3, s * 0.1), def.Accent, CFrame.new(0, 0, -s * 0.25), if blocky then Enum.Material.Neon else nil) -- chest
	for _, side in { -1, 1 } do
		piece(model, Block, Vector3.new(s * 0.14, s * 0.45, s * 0.14), def.Color, CFrame.new(side * s * 0.4, -s * 0.05, 0) * CFrame.Angles(0, 0, math.rad(side * 15))) -- arms
		piece(model, Block, Vector3.new(s * 0.16, s * 0.35, s * 0.16), def.Color, CFrame.new(side * s * 0.15, -s * 0.55, 0)) -- legs
	end
	local r = s * 0.38
	local head = CFrame.new(0, s * 0.55, 0)
	piece(model, shape, if blocky then Vector3.one * r * 1.8 else Vector3.new(r * 2.1, r * 1.8, r * 1.9), def.Color, head, if blocky then Enum.Material.Metal else nil)
	eyes(model, head, r, if blocky then def.Accent else nil)
	headTop(model, def, head, r)
	return body
end

function Pets.BuildModel(def: PetDef): Model
	local model = Instance.new("Model")
	model.Name = def.Id
	local s = def.Size
	local kind = BODY[def.Id] or "quad"
	local body = if kind == "bird" then bird(model, def, s)
		elseif kind == "fish" then fish(model, def, s)
		elseif kind == "turtle" then turtle(model, def, s)
		elseif kind == "octopus" then octopus(model, def, s)
		elseif kind == "biped" then biped(model, def, s, false)
		elseif kind == "robot" then biped(model, def, s, true)
		else quad(model, def, s, kind == "dragon")
	model.PrimaryPart = body
	-- Rare pets sparkle.
	if def.Rarity == "Epic" or def.Rarity == "Legendary" then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkle.Color = ColorSequence.new(Pets.Rarities[def.Rarity].Color)
		sparkle.Size = NumberSequence.new(0.4, 0)
		sparkle.Lifetime = NumberRange.new(0.6, 1)
		sparkle.Rate = if def.Rarity == "Legendary" then 10 else 5
		sparkle.Speed = NumberRange.new(1, 2)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.LightEmission = 1
		sparkle.Parent = body
	end
	return model
end

-- Move a pet model (and all its parts) to a new CFrame.
function Pets.Place(model: Model, cf: CFrame)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			local offset = p:GetAttribute("Offset") :: CFrame?
			p.CFrame = cf * (offset or CFrame.new())
		end
	end
end

-- An egg model for the hatching screen and egg shop.
function Pets.BuildEgg(egg: EggDef): Model
	local model = Instance.new("Model")
	model.Name = egg.Id
	local shell = piece(model, Enum.PartType.Ball, Vector3.new(3, 3.8, 3), egg.Color, CFrame.new())
	model.PrimaryPart = shell
	local rng = Random.new(#egg.Id)
	for _ = 1, 6 do
		local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.8, 0.8), rng:NextNumber(-1, 1)).Unit
		piece(model, Enum.PartType.Ball, Vector3.one * rng:NextNumber(0.5, 0.9), egg.Spots, CFrame.new(dir * Vector3.new(1.35, 1.7, 1.35)))
	end
	return model
end

return Pets
