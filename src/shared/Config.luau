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
}

Config.Throwables = {
	{ Id = "Pebble", Name = "Pebble", Price = 0, Multiplier = 1, Size = 1, Color = Color3.fromRGB(150, 150, 150), Shape = Enum.PartType.Ball },
	{ Id = "Apple", Name = "Apple", Price = 150, Multiplier = 1.5, Size = 1.3, Color = Color3.fromRGB(205, 40, 40), Shape = Enum.PartType.Ball },
	{ Id = "Brick", Name = "Brick", Price = 900, Multiplier = 2.2, Size = 1.4, Color = Color3.fromRGB(170, 85, 55), Shape = Enum.PartType.Block },
	{ Id = "Watermelon", Name = "Watermelon", Price = 4500, Multiplier = 3.2, Size = 2.2, Color = Color3.fromRGB(50, 150, 60), Shape = Enum.PartType.Ball },
	{ Id = "BowlingBall", Name = "Bowling Ball", Price = 20000, Multiplier = 4.5, Size = 2, Color = Color3.fromRGB(40, 50, 120), Shape = Enum.PartType.Ball },
	{ Id = "Anvil", Name = "Anvil", Price = 90000, Multiplier = 6.5, Size = 2.4, Color = Color3.fromRGB(60, 60, 65), Shape = Enum.PartType.Block },
	{ Id = "GoldenDuck", Name = "Golden Duck", Price = 400000, Multiplier = 10, Size = 2.2, Color = Color3.fromRGB(240, 190, 40), Shape = Enum.PartType.Ball },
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
	DoubleCoins = 0,
}

Config.DoubleCoinsMultiplier = 2

-- Saving -------------------------------------------------------------------

Config.DataStoreName = "PlayerData_v1"
Config.AutosaveInterval = 120

return Config
