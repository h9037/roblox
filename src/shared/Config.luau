--!strict
-- All the numbers that shape the game live here, so balancing never means
-- digging through gameplay code. Both the server and the client read this.

local Config = {}

-- Throwing ---------------------------------------------------------------

Config.ThrowCooldown = 0.6 -- seconds between throws (checked on the server)
Config.MaxChargeTime = 1.2 -- seconds of holding for a full-power throw
Config.MinPower = 0.35 -- a quick tap still throws at 35% power
Config.LaunchAngle = 40 -- degrees above the horizon
Config.CoinsPerStud = 0.25 -- base coins for each stud of distance
Config.FlightTimeout = 12 -- seconds before a throw is scored wherever it is

-- After landing, throws bounce and roll. Distance is counted where they stop.
Config.Bounciness = 0.35 -- 0 = thud, 1 = super ball
Config.RollFriction = 0.3 -- lower = rolls farther
Config.RollDamping = 0.9 -- how fast rolling slows down (higher = stops sooner)
Config.StopSpeed = 2 -- studs/second; slower than this counts as stopped
Config.MaxRollTime = 8 -- seconds of rolling before it's scored anyway

-- The power meter swings up and down while you hold. Let go near the top
-- for a PERFECT throw: it flies a bit farther and pays a bonus.
Config.MeterSpeed = 0.9 -- full up-and-down swings per second
Config.PerfectThreshold = 0.9 -- meter position (0-1) that counts as perfect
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
Config.FieldLength = 25000

Config.Zones = {
	{ From = 0, Color = Color3.fromRGB(110, 200, 90), Name = "Backyard" },
	{ From = 150, Color = Color3.fromRGB(255, 210, 63), Name = "Park" },
	{ From = 400, Color = Color3.fromRGB(255, 140, 60), Name = "Town" },
	{ From = 800, Color = Color3.fromRGB(255, 77, 141), Name = "City" },
	{ From = 1500, Color = Color3.fromRGB(230, 160, 60), Name = "Farm" },
	{ From = 2500, Color = Color3.fromRGB(240, 200, 110), Name = "Desert" },
	{ From = 3500, Color = Color3.fromRGB(155, 92, 255), Name = "Mountains" },
	{ From = 5000, Color = Color3.fromRGB(150, 220, 255), Name = "Tundra" },
	{ From = 6500, Color = Color3.fromRGB(47, 168, 255), Name = "Ocean" },
	{ From = 8500, Color = Color3.fromRGB(255, 80, 40), Name = "Volcano" },
	{ From = 11000, Color = Color3.fromRGB(255, 130, 200), Name = "Candy Land" },
	{ From = 14000, Color = Color3.fromRGB(170, 230, 255), Name = "Sky Islands" },
	{ From = 18000, Color = Color3.fromRGB(80, 60, 160), Name = "Space" },
}

-- Built-in Studio sounds so nothing needs uploading. Swap in your own
-- sound IDs ("rbxassetid://123") from the Creator Store later.
Config.Sounds = {
	Throw = "rbxasset://sounds/swoosh.wav",
	Land = "rbxasset://sounds/electronicpingshort.wav",
	Perfect = "rbxasset://sounds/electronicpingshort.wav", -- played at a higher pitch
	Buy = "rbxasset://sounds/electronicpingshort.wav",
	Click = "rbxasset://sounds/button.wav",
	Error = "rbxasset://sounds/uuhhh.mp3",
}

-- Strength upgrades --------------------------------------------------------

Config.Strength = {
	BaseSpeed = 70, -- launch speed (studs/second) at level 1
	SpeedPerLevel = 7,
	MaxLevel = 150,
	CostBase = 20,
	CostGrowth = 1.17,
}

function Config.StrengthCost(level: number): number
	-- Price to go from `level` to `level + 1`.
	return math.floor(Config.Strength.CostBase * Config.Strength.CostGrowth ^ (level - 1))
end

function Config.LaunchSpeed(level: number): number
	return Config.Strength.BaseSpeed + Config.Strength.SpeedPerLevel * (level - 1)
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
}

local Ball, Block = Enum.PartType.Ball, Enum.PartType.Block
local rgb = Color3.fromRGB

-- Pacing: each item costs about 2-2.5x the one before and pays about 1.4x
-- more. Tested with a simulated player: the next item takes ~10-20 throws
-- early, ~30-60 in the middle, ~90 for the Golden Duck, and the last two are
-- long stretch goals for the far zones.
Config.Throwables = {
	{ Id = "Pebble", Name = "Pebble", Price = 0, Multiplier = 1, Size = 1, Color = rgb(150, 150, 150), Shape = Ball },
	{ Id = "TennisBall", Name = "Tennis Ball", Price = 60, Multiplier = 1.5, Size = 1.1, Color = rgb(210, 240, 60), Shape = Ball },
	{ Id = "Apple", Name = "Apple", Price = 150, Multiplier = 2, Size = 1.3, Color = rgb(205, 40, 40), Shape = Ball },
	{ Id = "OldShoe", Name = "Old Shoe", Price = 400, Multiplier = 3, Size = 1.3, Color = rgb(120, 80, 50), Shape = Block },
	{ Id = "Brick", Name = "Brick", Price = 900, Multiplier = 4.5, Size = 1.4, Color = rgb(170, 85, 55), Shape = Block },
	{ Id = "Coconut", Name = "Coconut", Price = 2000, Multiplier = 6.5, Size = 1.8, Color = rgb(110, 75, 45), Shape = Ball },
	{ Id = "Watermelon", Name = "Watermelon", Price = 4500, Multiplier = 9, Size = 2.2, Color = rgb(50, 150, 60), Shape = Ball },
	{ Id = "Pumpkin", Name = "Pumpkin", Price = 10000, Multiplier = 13, Size = 2.3, Color = rgb(245, 140, 30), Shape = Ball },
	{ Id = "BowlingBall", Name = "Bowling Ball", Price = 22000, Multiplier = 18, Size = 2, Color = rgb(40, 50, 120), Shape = Ball, Material = Enum.Material.Glass },
	{ Id = "Toaster", Name = "Toaster", Price = 50000, Multiplier = 25, Size = 2, Color = rgb(200, 205, 215), Shape = Block, Material = Enum.Material.Metal },
	{ Id = "Anvil", Name = "Anvil", Price = 110000, Multiplier = 35, Size = 2.4, Color = rgb(60, 60, 65), Shape = Block, Material = Enum.Material.Metal },
	{ Id = "TreasureChest", Name = "Treasure Chest", Price = 250000, Multiplier = 48, Size = 2.4, Color = rgb(190, 130, 50), Shape = Block, Material = Enum.Material.Wood },
	{ Id = "DiscoBall", Name = "Disco Ball", Price = 550000, Multiplier = 65, Size = 2.2, Color = rgb(220, 220, 240), Shape = Ball, Material = Enum.Material.Foil },
	{ Id = "GoldenDuck", Name = "Golden Duck", Price = 1200000, Multiplier = 90, Size = 2.2, Color = rgb(240, 190, 40), Shape = Ball, Material = Enum.Material.Foil },
	{ Id = "Meteor", Name = "Meteor", Price = 3000000, Multiplier = 130, Size = 3, Color = rgb(255, 90, 30), Shape = Ball, Material = Enum.Material.Neon },
	{ Id = "MiniMoon", Name = "Mini Moon", Price = 8000000, Multiplier = 190, Size = 3.2, Color = rgb(225, 225, 235), Shape = Ball, Material = Enum.Material.Slate },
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

-- Rebirth -----------------------------------------------------------------
-- Reset coins, strength and throwables for a permanent boost. Each rebirth
-- needs a higher strength level than the last.
Config.Rebirth = {
	BaseLevel = 40, -- strength needed for the first rebirth
	LevelPerRebirth = 10, -- extra strength needed for each rebirth after that
	CoinBonus = 0.5, -- +50% coins per rebirth (1 rebirth = x1.5, 2 = x2, ...)
	PowerBonus = 0.05, -- +5% throw power per rebirth, to reach farther zones
}

function Config.RebirthLevel(rebirths: number): number
	return math.min(Config.Rebirth.BaseLevel + Config.Rebirth.LevelPerRebirth * rebirths, Config.Strength.MaxLevel)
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
Config.StudioTestCoins = 600000

-- Saving -------------------------------------------------------------------

Config.DataStoreName = "PlayerData_v1"
Config.AutosaveInterval = 120

return Config
