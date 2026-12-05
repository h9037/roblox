--!strict
-- All the numbers that shape the game live here, so balancing never means
-- digging through gameplay code. Both the server and the client read this.

local Config = {}

-- Throwing ---------------------------------------------------------------

Config.ThrowCooldown = 0.6 -- seconds between throws (checked on the server)
Config.MaxChargeTime = 1.2 -- seconds of holding for a full-power throw
Config.MinPower = 0.35 -- a quick tap still throws at 35% power
Config.LaunchAngle = 40 -- only sets how far a throw goes (as if thrown at this angle)
-- Throws fly low and flat so you can see the world go by. The total distance
-- is split between the flight, a few forward bounces and a final roll.
Config.MaxFlightHeight = 150 -- studs above the launch point at the top of the arc
Config.MaxFlightTime = 10 -- seconds in the air for the longest throws
Config.FlightShare = 0.7 -- part of the distance covered in the air
Config.BounceShare = 0.12 -- part covered by the bounces (the rest is the roll)
Config.Bounces = 3
-- Very strong throws get squeezed so even a fully maxed player lands just
-- before the end of the map: distances up to SoftCapStart are unchanged,
-- beyond that each extra stud counts for less and less.
Config.SoftCapStart = 30000
Config.SoftCapEnd = 49700 -- keep just short of FieldLength
Config.CoinsPerStud = 0.25 -- base coins for each stud of distance
Config.FlightTimeout = 15 -- seconds before a throw is scored wherever it is

-- After landing, throws bounce and roll. Distance is counted where they stop.
Config.Bounciness = 0.35 -- 0 = thud, 1 = super ball
Config.RollFriction = 0.3 -- lower = rolls farther
Config.StopSpeed = 2 -- studs/second; slower than this counts as stopped
Config.MaxRollTime = 16 -- seconds of rolling before it's scored anyway

-- The power meter swings up and down while you hold. Let go near the top
-- for a PERFECT throw: it flies a bit farther and pays a bonus.
Config.MeterSpeed = 0.9 -- full up-and-down swings per second
Config.PerfectThreshold = 0.94 -- meter position (0-1) that counts as perfect (top 6%)
Config.MeterEase = 1.7 -- above 1 = the needle speeds up near the PERFECT end (1 = steady)
Config.PerfectSpeedBonus = 1.12 -- launch speed multiplier for a perfect throw
Config.PerfectCoinBonus = 1.5 -- coin multiplier for a perfect throw

-- Colors used across the UI and the world, so the whole game feels like one style.
Config.Theme = {
	Yellow = Color3.fromRGB(255, 210, 63),
	Orange = Color3.fromRGB(255, 122, 26),
	Pink = Color3.fromRGB(255, 77, 141),
	Purple = Color3.fromRGB(155, 92, 255),
	Blue = Color3.fromRGB(47, 168, 255),
	Green = Color3.fromRGB(61, 220, 132),
	Ink = Color3.fromRGB(27, 27, 47),
	White = Color3.fromRGB(255, 255, 255),
}

-- Distance zones along the field, each with its own color, name and scenery
-- (scenery is built in src/server/World.luau). Zones get longer the farther
-- out they are, so there is always somewhere new to reach.
Config.ThrowLineZ = 17 -- every throw starts here (front of the launch pad); distance signs count from it
Config.FieldLength = 50000 -- if you change this, change SoftCapEnd too

Config.Zones = {
	{ From = 0, Color = Color3.fromRGB(110, 200, 90), Name = "Backyard" },
	{ From = 150, Color = Color3.fromRGB(255, 210, 63), Name = "Park" },
	{ From = 400, Color = Color3.fromRGB(255, 140, 60), Name = "Town" },
	{ From = 800, Color = Color3.fromRGB(255, 77, 141), Name = "City" },
	{ From = 1500, Color = Color3.fromRGB(230, 160, 60), Name = "Farm" },
	{ From = 2500, Color = Color3.fromRGB(240, 200, 110), Name = "Desert" },
	{ From = 3500, Color = Color3.fromRGB(60, 190, 255), Name = "Waterfalls" },
	{ From = 5000, Color = Color3.fromRGB(150, 220, 255), Name = "Tundra" },
	{ From = 6500, Color = Color3.fromRGB(47, 168, 255), Name = "Ocean" },
	{ From = 8500, Color = Color3.fromRGB(255, 80, 40), Name = "Volcano" },
	{ From = 11000, Color = Color3.fromRGB(255, 130, 200), Name = "Candy Land" },
	{ From = 14000, Color = Color3.fromRGB(170, 230, 255), Name = "Sky Islands" },
	{ From = 18000, Color = Color3.fromRGB(80, 60, 160), Name = "Space" },
	{ From = 24000, Color = Color3.fromRGB(150, 140, 160), Name = "Asteroid Belt" },
	{ From = 30000, Color = Color3.fromRGB(120, 240, 120), Name = "Alien World" },
	{ From = 37000, Color = Color3.fromRGB(200, 80, 255), Name = "Galaxy" },
	{ From = 44000, Color = Color3.fromRGB(255, 200, 40), Name = "Cosmic Edge" },
}

-- Built-in Studio sounds so nothing needs uploading. Swap in your own
-- sound IDs ("rbxassetid://123") from the Creator Store later.
Config.Sounds = {
	Throw = "rbxassetid://9120769331",
	Land = "rbxassetid://74176996081142", -- first touch down
	Perfect = "", -- no sound (removed: it played too often)
	Coins = "rbxassetid://109742263473623", -- coins paid out when a throw stops
	Buy = "rbxassetid://134810204798705", -- buying anything
	Click = "rbxassetid://17815910619",
	Error = "rbxassetid://2390695935",
	Hatch = "rbxassetid://131062346522473", -- egg cracks open
	Rebirth = "rbxassetid://74093722719233",
	NewBest = "rbxassetid://120657237573902",
}
-- How loud each sound is: 0 = silent, 1 = loudest. Change any number here.
Config.SoundVolumes = {
	Throw = 0.6,
	Land = 0.3,
	Perfect = 0.3,
	Coins = 0.6,
	Buy = 0.6,
	Click = 0.6,
	Error = 0.6,
	Hatch = 0.6,
	Rebirth = 0.6,
	NewBest = 0.3,
}

-- Background music: these tracks play one after another in a shuffled order,
-- then reshuffle. Add or remove IDs freely ("rbxassetid://" + the number).
Config.Music = {
	Tracks = {
		"rbxassetid://74759151153855",
		"rbxassetid://133045793536506",
		"rbxassetid://82166860704964",
		"rbxassetid://116943652471824",
		"rbxassetid://135591605237065",
		"rbxassetid://104290312473416",
	},
	Volume = 0.3, -- 0 = silent, 1 = loudest
}

-- Strength upgrades --------------------------------------------------------

Config.Strength = {
	BaseSpeed = 70, -- launch speed (studs/second) at level 1
	SpeedPerLevel = 7,
	MaxLevel = 250, -- max strength reaches the end of the map (with a few rebirths)
	CostBase = 20,
	CostGrowth = 1.17, -- each level costs 17% more...
	LateLevel = 100, -- ...until this level,
	LateGrowth = 1.08, -- then only 8% more, so the late levels stay reachable
}

function Config.StrengthCost(level: number): number
	-- Price to go from `level` to `level + 1`.
	local s = Config.Strength
	local early = math.min(level, s.LateLevel) - 1
	local late = math.max(0, level - s.LateLevel)
	return math.floor(s.CostBase * s.CostGrowth ^ early * s.LateGrowth ^ late)
end

function Config.LaunchSpeed(level: number): number
	return Config.Strength.BaseSpeed + Config.Strength.SpeedPerLevel * (level - 1)
end

-- How far a throw goes in total, from its launch speed.
function Config.ThrowDistance(speed: number, gravity: number): number
	local raw = speed * speed * math.sin(math.rad(Config.LaunchAngle) * 2) / gravity
	local knee, top = Config.SoftCapStart, Config.SoftCapEnd
	if raw <= knee then
		return raw
	end
	return knee + (top - knee) * (1 - math.exp(-(raw - knee) / (top - knee)))
end

-- True while Studio is set to test as a new or maxed-out player.
function Config.StudioTesting(isStudio: boolean): boolean
	return isStudio and (Config.StudioFreshStart or Config.StudioMaxOut)
end

-- Throwables ---------------------------------------------------------------
-- Heavier, sillier objects pay more per stud. Add new ones to the end.

export type Throwable = {
	Id: string,
	Name: string,
	Price: number,
	Multiplier: number,
	Size: number,
	Color: Color3,
	Shape: Enum.PartType,
	Material: Enum.Material?, -- optional, defaults to SmoothPlastic
	Unlock: number?, -- best throw (studs) needed before it can be bought
}

local Ball, Block = Enum.PartType.Ball, Enum.PartType.Block
local rgb = Color3.fromRGB

-- Unlock = best throw needed before an item can be bought, so new items
-- arrive as you reach new zones. Pacing: each item costs about 2-3x the one
-- before and pays about 1.4-1.75x more. Tested with a simulated player: ~10-50 throws
-- per item early, a few hundred late, and the last ones need many rebirths.
Config.Throwables = {
	{ Id = "Pebble", Name = "Pebble", Price = 0, Multiplier = 1, Size = 1, Color = rgb(150, 150, 150), Shape = Ball, Unlock = 0 },
	{ Id = "TennisBall", Name = "Tennis Ball", Price = 60, Multiplier = 1.5, Size = 1.1, Color = rgb(210, 240, 60), Shape = Ball, Unlock = 0 },
	{ Id = "Apple", Name = "Apple", Price = 150, Multiplier = 2, Size = 1.3, Color = rgb(205, 40, 40), Shape = Ball, Unlock = 50 },
	{ Id = "OldShoe", Name = "Old Shoe", Price = 400, Multiplier = 3, Size = 1.3, Color = rgb(120, 80, 50), Shape = Block, Unlock = 100 },
	{ Id = "Brick", Name = "Brick", Price = 900, Multiplier = 4.5, Size = 1.4, Color = rgb(170, 85, 55), Shape = Block, Unlock = 150 },
	{ Id = "Coconut", Name = "Coconut", Price = 2000, Multiplier = 6.5, Size = 1.8, Color = rgb(110, 75, 45), Shape = Ball, Unlock = 250 },
	{ Id = "Watermelon", Name = "Watermelon", Price = 4500, Multiplier = 9, Size = 2.2, Color = rgb(50, 150, 60), Shape = Ball, Unlock = 400 },
	{ Id = "Pumpkin", Name = "Pumpkin", Price = 10000, Multiplier = 13, Size = 2.3, Color = rgb(245, 140, 30), Shape = Ball, Unlock = 600 },
	{ Id = "BowlingBall", Name = "Bowling Ball", Price = 22000, Multiplier = 18, Size = 2, Color = rgb(40, 50, 120), Shape = Ball, Material = Enum.Material.Glass, Unlock = 800 },
	{ Id = "Toaster", Name = "Toaster", Price = 50000, Multiplier = 25, Size = 2, Color = rgb(200, 205, 215), Shape = Block, Material = Enum.Material.Metal, Unlock = 1100 },
	{ Id = "Anvil", Name = "Anvil", Price = 110000, Multiplier = 35, Size = 2.4, Color = rgb(60, 60, 65), Shape = Block, Material = Enum.Material.Metal, Unlock = 1500 },
	{ Id = "TreasureChest", Name = "Treasure Chest", Price = 250000, Multiplier = 48, Size = 2.4, Color = rgb(190, 130, 50), Shape = Block, Material = Enum.Material.Wood, Unlock = 2000 },
	{ Id = "DiscoBall", Name = "Disco Ball", Price = 550000, Multiplier = 65, Size = 2.2, Color = rgb(220, 220, 240), Shape = Ball, Material = Enum.Material.Foil, Unlock = 2500 },
	{ Id = "GoldenDuck", Name = "Golden Duck", Price = 1200000, Multiplier = 90, Size = 2.2, Color = rgb(240, 190, 40), Shape = Ball, Material = Enum.Material.Foil, Unlock = 3000 },
	{ Id = "Meteor", Name = "Meteor", Price = 3000000, Multiplier = 130, Size = 3, Color = rgb(255, 90, 30), Shape = Ball, Material = Enum.Material.Neon, Unlock = 3500 },
	{ Id = "MiniMoon", Name = "Mini Moon", Price = 8000000, Multiplier = 190, Size = 3.2, Color = rgb(225, 225, 235), Shape = Ball, Material = Enum.Material.Slate, Unlock = 4200 },
	-- Far zones: these need a long best throw (so usually a few rebirths).
	{ Id = "FrozenFish", Name = "Frozen Fish", Price = 25e6, Multiplier = 330, Size = 2.4, Color = rgb(150, 210, 255), Shape = Block, Material = Enum.Material.Ice, Unlock = 5000 },
	{ Id = "IceBlock", Name = "Ice Block", Price = 80e6, Multiplier = 580, Size = 3, Color = rgb(190, 235, 255), Shape = Block, Material = Enum.Material.Ice, Unlock = 5800 },
	{ Id = "Anchor", Name = "Anchor", Price = 250e6, Multiplier = 1000, Size = 3, Color = rgb(70, 75, 90), Shape = Block, Material = Enum.Material.Metal, Unlock = 6500 },
	{ Id = "GiantPearl", Name = "Giant Pearl", Price = 800e6, Multiplier = 1800, Size = 3, Color = rgb(250, 240, 245), Shape = Ball, Material = Enum.Material.Foil, Unlock = 7500 },
	{ Id = "LavaRock", Name = "Lava Rock", Price = 2.5e9, Multiplier = 3100, Size = 3.2, Color = rgb(255, 90, 30), Shape = Ball, Material = Enum.Material.CrackedLava, Unlock = 8500 },
	{ Id = "DragonEgg", Name = "Dragon Egg", Price = 8e9, Multiplier = 5500, Size = 3.2, Color = rgb(120, 40, 160), Shape = Ball, Material = Enum.Material.Slate, Unlock = 9700 },
	{ Id = "GiantGumball", Name = "Giant Gumball", Price = 25e9, Multiplier = 9500, Size = 3.2, Color = rgb(255, 80, 170), Shape = Ball, Unlock = 11000 },
	{ Id = "BirthdayCake", Name = "Birthday Cake", Price = 85e9, Multiplier = 16500, Size = 3.4, Color = rgb(255, 190, 220), Shape = Block, Unlock = 12500 },
	{ Id = "RainbowOrb", Name = "Rainbow Orb", Price = 280e9, Multiplier = 29000, Size = 3.2, Color = rgb(150, 120, 255), Shape = Ball, Material = Enum.Material.Neon, Unlock = 14000 },
	{ Id = "ThunderCloud", Name = "Thunder Cloud", Price = 900e9, Multiplier = 51000, Size = 3.6, Color = rgb(90, 95, 120), Shape = Ball, Unlock = 16000 },
	{ Id = "Satellite", Name = "Satellite", Price = 2.8e12, Multiplier = 90000, Size = 3.4, Color = rgb(200, 205, 220), Shape = Block, Material = Enum.Material.DiamondPlate, Unlock = 18000 },
	{ Id = "UFO", Name = "UFO", Price = 9e12, Multiplier = 155000, Size = 3.6, Color = rgb(120, 255, 140), Shape = Ball, Material = Enum.Material.Foil, Unlock = 20000 },
	{ Id = "BlackHole", Name = "Black Hole", Price = 30e12, Multiplier = 275000, Size = 3.8, Color = rgb(20, 10, 35), Shape = Ball, Material = Enum.Material.Glass, Unlock = 22500 },
	{ Id = "MiniSun", Name = "Mini Sun", Price = 95e12, Multiplier = 480000, Size = 4, Color = rgb(255, 200, 40), Shape = Ball, Material = Enum.Material.Neon, Unlock = 24500 },
	{ Id = "Asteroid", Name = "Asteroid", Price = 300e12, Multiplier = 840000, Size = 4, Color = rgb(130, 120, 115), Shape = Ball, Material = Enum.Material.Slate, Unlock = 27000 },
	{ Id = "Comet", Name = "Comet", Price = 1e15, Multiplier = 1.5e6, Size = 4, Color = rgb(120, 220, 255), Shape = Ball, Material = Enum.Material.Neon, Unlock = 31000 },
	{ Id = "AlienPod", Name = "Alien Pod", Price = 3.2e15, Multiplier = 2.6e6, Size = 4.2, Color = rgb(120, 255, 120), Shape = Ball, Material = Enum.Material.Glass, Unlock = 35000 },
	{ Id = "Supernova", Name = "Supernova", Price = 10e15, Multiplier = 4.5e6, Size = 4.4, Color = rgb(255, 120, 220), Shape = Ball, Material = Enum.Material.Neon, Unlock = 40000 },
	{ Id = "GalaxyOrb", Name = "Galaxy Orb", Price = 33e15, Multiplier = 8e6, Size = 4.6, Color = rgb(140, 80, 255), Shape = Ball, Material = Enum.Material.Neon, Unlock = 45000 },
	{ Id = "BigBang", Name = "Big Bang", Price = 100e15, Multiplier = 14e6, Size = 5, Color = rgb(255, 255, 255), Shape = Ball, Material = Enum.Material.Neon, Unlock = 49000 },
} :: { Throwable }

function Config.GetThrowable(id: string): Throwable?
	for _, t in Config.Throwables do
		if t.Id == id then
			return t
		end
	end
	return nil
end

-- Monetization -------------------------------------------------------------
-- After you create a game pass in the Creator Hub, paste its ID here.
-- While an ID is 0 the pass is simply switched off.

Config.GamePasses = {
	DoubleCoins = 2108610315,
	AutoThrow = 2108975573, -- throws for you over and over (players can turn it on/off)
	ExtraPetSlots = 2108382336, -- +2 pets out at once
}

-- How Auto Throw aims: it lets go somewhere in this part of the meter,
-- so it's handy but a skilled player timing PERFECT still does better.
Config.AutoThrowMin = 0.6
Config.AutoThrowMax = 0.92

Config.DoubleCoinsMultiplier = 2

-- Coin packs (developer products: can be bought again and again).
-- Create each one in the Creator Hub under Monetization > Developer Products
-- and paste its ID here. The coins grow with the player's strength level so
-- a pack is always worth having. The shop button hides while all IDs are 0.
Config.CoinPacks = {
	{ Name = "Pile of Coins", ProductId = 3739298519, Strength = 3 }, -- worth ~3 strength upgrades
	{ Name = "Bag of Coins", ProductId = 3739298798, Strength = 12 },
	{ Name = "Vault of Coins", ProductId = 3739298932, Strength = 40 },
}

function Config.CoinPackAmount(pack: { Strength: number }, strengthLevel: number): number
	return math.floor(math.max(1000, Config.StrengthCost(strengthLevel)) * pack.Strength)
end

-- 1234567 -> "1.2M" (for text on the server; the client UI uses Ui.short).
function Config.Short(n: number): string
	n = math.floor(n)
	for _, u in { { 1e18, "Qi" }, { 1e15, "Qa" }, { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } } do
		if n >= u[1] then
			return (("%.1f%s"):format(n / u[1], u[2]):gsub("%.0(%a)", "%1"))
		end
	end
	return tostring(n)
end

-- Codes ---------------------------------------------------------------------
-- Players type these into the CODES box. Each works once per player.
-- Coins = how many strength upgrades' worth of coins it gives (so it's
-- useful at any level). Tokens = Rebirth Tokens. Expires = "YYYY-MM-DD"
-- (optional). Set Enabled = false to keep a code ready for later.
export type Code = { Coins: number?, Tokens: number?, Expires: string?, Enabled: boolean? }
Config.Codes = {
	RELEASE = { Coins = 5 },
	TOSS = { Coins = 3 },
	["1KLIKES"] = { Coins = 10, Tokens = 2, Enabled = false }, -- turn on at 1,000 likes
} :: { [string]: Code }

-- Rebirth -----------------------------------------------------------------
-- Reset coins, strength and throwables for a permanent boost. Each rebirth
-- needs a higher strength level than the last (up to the max level).
-- Every rebirth also pays Rebirth Tokens: the longer you hold out past the
-- required level, the more you get. Tokens buy permanent upgrades below.
Config.Rebirth = {
	BaseLevel = 90, -- strength needed for the first rebirth
	LevelPerRebirth = 12, -- extra strength needed for each rebirth after that (90, 102, 114, ...)
	BaseTokens = 3, -- tokens for rebirthing right at the required level (+1 more per rebirth done)
	LevelsPerToken = 3, -- +1 token for every 3 strength levels past the requirement
	CoinBonus = 0.5, -- +50% coins per rebirth (1 rebirth = x1.5, 2 = x2, ...)
	PowerBonus = 0.05, -- +5% throw power per rebirth, to reach farther zones
}

function Config.RebirthLevel(rebirths: number): number
	return math.min(Config.Rebirth.BaseLevel + Config.Rebirth.LevelPerRebirth * rebirths, Config.Strength.MaxLevel)
end

function Config.RebirthTokens(rebirths: number, strengthLevel: number): number
	local extra = math.max(0, strengthLevel - Config.RebirthLevel(rebirths))
	return Config.Rebirth.BaseTokens + rebirths + math.floor(extra / Config.Rebirth.LevelsPerToken)
end

-- Other ways to earn Rebirth Tokens while playing.
Config.TokenRewards = {
	MilestoneStuds = 1000, -- +1 token each time your best throw passes a new 1,000 studs
	PerfectsPerToken = 20, -- +1 token for every 20 PERFECT throws
	Daily = { 1, 1, 1, 2, 1, 1, 5 }, -- tokens from the daily gift on days 1-7
}

-- Permanent upgrades bought with Rebirth Tokens (they never reset).
-- Cost of the next level = BaseCost + CostStep * current level.
export type Upgrade = { Id: string, Name: string, Desc: string, Max: number, BaseCost: number, CostStep: number, PerLevel: number }
Config.Upgrades = {
	{ Id = "Coins", Name = "Coin Boost", Desc = "+10% coins per level", Max = 25, BaseCost = 2, CostStep = 1, PerLevel = 0.1 },
	{ Id = "Power", Name = "Throw Power", Desc = "+3% throw power per level", Max = 15, BaseCost = 3, CostStep = 2, PerLevel = 0.03 },
	{ Id = "HeadStart", Name = "Head Start", Desc = "Start each rebirth 5 strength levels higher", Max = 10, BaseCost = 2, CostStep = 2, PerLevel = 5 },
	{ Id = "PetLuck", Name = "Pet Luck", Desc = "+15% chance of rare pets per level", Max = 10, BaseCost = 3, CostStep = 2, PerLevel = 0.15 },
} :: { Upgrade }

function Config.GetUpgrade(id: string): Upgrade?
	for _, u in Config.Upgrades do
		if u.Id == id then
			return u
		end
	end
	return nil
end

function Config.UpgradeCost(u: Upgrade, level: number): number
	return u.BaseCost + u.CostStep * level
end

-- Effect of an upgrade at a level, e.g. Coin Boost 3 -> 0.3 (+30%).
function Config.UpgradeValue(id: string, level: number?): number
	local u = Config.GetUpgrade(id)
	return if u then u.PerLevel * (level or 0) else 0
end

function Config.RebirthCoinMultiplier(rebirths: number): number
	return 1 + Config.Rebirth.CoinBonus * rebirths
end

function Config.RebirthPowerMultiplier(rebirths: number): number
	return 1 + Config.Rebirth.PowerBonus * rebirths
end

-- Daily reward ----------------------------------------------------------------
-- Claim once a day. Coming back on consecutive days grows the reward over a
-- 7-day streak; missing more than two days restarts it.
Config.Daily = {
	Cooldown = 20 * 3600, -- seconds before the next claim (20h so it's easy to do daily)
	StreakWindow = 48 * 3600, -- claim within this long or the streak resets
	Days = 7,
}

function Config.DailyReward(strengthLevel: number, streakDay: number): number
	-- Scales with progress so it's always worth claiming.
	local base = math.max(100, Config.StrengthCost(strengthLevel))
	return math.floor(base * (1 + 0.5 * (streakDay - 1)))
end

-- Leaderboard -------------------------------------------------------------------
Config.LeaderboardName = "BestThrow_v1"
Config.LeaderboardSize = 10
Config.LeaderboardRefresh = 60 -- seconds

-- Testing ------------------------------------------------------------------
-- Only works when playing in Roblox Studio, never in the real game: you
-- start each Studio test with at least this many coins. Set to 0 to turn off.
-- (If Studio saving is on, these coins do get saved to your own account.)
Config.StudioTestCoins = 0 -- keep at 0 for launch (2e12 = enough to max out and rebirth)
-- Studio only: true = every Studio test starts as a brand new player (your
-- saved Studio progress is wiped) and game passes you own are ignored, so
-- you play with no help. Set back to false to keep progress between tests.
Config.StudioFreshStart = true
-- Studio only: start each test at least at this strength level (90 = enough
-- for the first rebirth). Set to 0 to turn off. Must be 0 before launch.
Config.StudioStrength = 90
-- Studio only: true = every Studio test starts fully maxed out (max strength,
-- max rebirths, every throwable, all upgrades, the best pets, every pass).
-- Overrides StudioFreshStart. Set to false when you're done.
Config.StudioMaxOut = false

-- Saving -------------------------------------------------------------------

Config.DataStoreName = "PlayerData_v1"
Config.AutosaveInterval = 120

return Config
