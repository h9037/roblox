--!strict
-- Server entry point: sets up remotes, player data, throwing and the shop.
-- The server decides everything that affects coins, so exploiters can't
-- simply tell it "give me a million coins".

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Pets = require(ReplicatedStorage.Shared.Pets)
local ThrowableLooks = require(ReplicatedStorage.Shared.ThrowableLooks)
local PlayerData = require(script.Parent.PlayerData)
local World = require(script.Parent.World)
local Leaderboard = require(script.Parent.Leaderboard)
local EggStands = require(script.Parent.EggStands)

World.Build()
Leaderboard.Start()
EggStands.Build()

-- Remotes -----------------------------------------------------------------
-- Request: client -> server, (action: string, arg: any)
-- State:   server -> client, full snapshot of that player's progress
-- Launched: server -> client, a throw just left your hand (perfect: boolean)
-- Landed:  server -> client, the throw first hit the ground (position)
-- Thrown:  server -> client, the throw stopped rolling: result (distance, coins)
-- Hatched: server -> client, an egg was opened: { Egg, Pet, Uid, Equipped }
-- CodeResult: server -> client, (ok: boolean, message: string)

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local requestRemote = Instance.new("RemoteEvent")
requestRemote.Name = "Request"
requestRemote.Parent = remotes
local stateRemote = Instance.new("RemoteEvent")
stateRemote.Name = "State"
stateRemote.Parent = remotes
local thrownRemote = Instance.new("RemoteEvent")
thrownRemote.Name = "Thrown"
thrownRemote.Parent = remotes
local landedRemote = Instance.new("RemoteEvent")
landedRemote.Name = "Landed"
landedRemote.Parent = remotes
local launchedRemote = Instance.new("RemoteEvent")
launchedRemote.Name = "Launched"
launchedRemote.Parent = remotes
local hatchedRemote = Instance.new("RemoteEvent")
hatchedRemote.Name = "Hatched"
hatchedRemote.Parent = remotes
local codeRemote = Instance.new("RemoteEvent")
codeRemote.Name = "CodeResult"
codeRemote.Parent = remotes
remotes.Parent = ReplicatedStorage

-- Thrown objects live in a "persistent" model so they keep showing on
-- everyone's screen however far they fly (Roblox normally only loads parts
-- near your character).
local projectiles = Instance.new("Model")
projectiles.Name = "Projectiles"
projectiles.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
projectiles.Parent = Workspace

-- Game passes ---------------------------------------------------------------

local passCache: { [Player]: { [string]: boolean } } = {}

local function ownsPass(player: Player, passName: string): boolean
	local id = (Config.GamePasses :: any)[passName] :: number
	if not id or id == 0 then
		return false
	end
	local cached = passCache[player]
	if cached and cached[passName] ~= nil then
		return cached[passName]
	end
	if RunService:IsStudio() and Config.StudioMaxOut then
		return true -- testing maxed out: every pass
	end
	if RunService:IsStudio() and Config.StudioFreshStart then
		return false -- testing as a new player: only passes bought this session count
	end
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
	end)
	local result = ok and owns == true
	passCache[player] = passCache[player] or {}
	passCache[player][passName] = result
	return result
end

-- Pets --------------------------------------------------------------------------

local function petSlots(player: Player): number
	return Pets.BaseSlots + (if ownsPass(player, "ExtraPetSlots") then Pets.ExtraSlotsFromPass else 0)
end

local function findPet(data: PlayerData.Data, uid: any): (number?, PlayerData.Pet?)
	for i, pet in data.Pets do
		if pet.Uid == uid then
			return i, pet
		end
	end
	return nil, nil
end

-- Equipped pets add up: two +25% pets = +50% coins.
local function petBoost(data: PlayerData.Data): number
	local total = 0
	for _, uid in data.EquippedPets do
		local _, pet = findPet(data, uid)
		local def = pet and Pets.Get(pet.Id)
		if def then
			total += def.Boost
		end
	end
	return total
end

-- Everyone's client draws the pets following each player, so the server
-- lists which ones are out in an attribute on the player ("Puppy,Kitty").
-- Freshly hatched pets stay hidden until the player's hatch animation has
-- finished revealing them (the client says "HatchSeen", or a timeout).
local unrevealed: { [Player]: { [number]: boolean } } = {}

local function updatePetAttribute(player: Player, data: PlayerData.Data)
	local slots = petSlots(player)
	while #data.EquippedPets > slots do
		table.remove(data.EquippedPets)
	end
	local hidden = unrevealed[player]
	local ids = {}
	for _, uid in data.EquippedPets do
		local _, pet = findPet(data, uid)
		if pet and not (hidden and hidden[uid]) then
			table.insert(ids, pet.Id)
		end
	end
	player:SetAttribute("Pets", table.concat(ids, ","))
end

local function coinMultiplier(player: Player): number
	local data = PlayerData.Get(player)
	local m = if data
		then Config.RebirthCoinMultiplier(data.Rebirths)
			* (1 + petBoost(data))
			* (1 + Config.UpgradeValue("Coins", data.Upgrades.Coins))
		else 1
	if ownsPass(player, "DoubleCoins") then
		m *= Config.DoubleCoinsMultiplier
	end
	return m
end

-- Daily reward helper: is it ready, which streak day is next, how long to wait.
local function dailyInfo(data: PlayerData.Data): (boolean, number, number)
	local since = os.time() - data.LastDaily
	local ready = data.LastDaily == 0 or since >= Config.Daily.Cooldown
	local keepsStreak = data.LastDaily ~= 0 and since <= Config.Daily.StreakWindow
	local nextDay = if keepsStreak then (data.DailyStreak % Config.Daily.Days) + 1 else 1
	return ready, nextDay, math.max(0, Config.Daily.Cooldown - since)
end

-- Sending state to the client ------------------------------------------------

local function pushState(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats then
		local coins = leaderstats:FindFirstChild("Coins") :: IntValue
		local best = leaderstats:FindFirstChild("Best") :: IntValue
		-- IntValues top out around 9 quintillion, so cap what the board shows.
		coins.Value = math.min(math.floor(data.Coins), 2 ^ 62)
		best.Value = math.floor(data.BestThrow)
		local rebirths = leaderstats:FindFirstChild("Rebirths") :: IntValue
		rebirths.Value = data.Rebirths
	end
	local dailyReady, dailyDay, dailyWait = dailyInfo(data)
	stateRemote:FireClient(player, {
		Coins = data.Coins,
		StrengthLevel = data.StrengthLevel,
		Owned = data.Owned,
		Equipped = data.Equipped,
		BestThrow = data.BestThrow,
		TotalThrows = data.TotalThrows,
		DoubleCoins = ownsPass(player, "DoubleCoins"),
		AutoThrow = ownsPass(player, "AutoThrow"),
		Rebirths = data.Rebirths,
		Discovered = data.Discovered,
		DailyReady = dailyReady,
		DailyDay = dailyDay,
		DailyReward = Config.DailyReward(data.StrengthLevel, dailyDay),
		DailyWait = dailyWait,
		Pets = data.Pets,
		EquippedPets = data.EquippedPets,
		PetSlots = petSlots(player),
		PetBoost = petBoost(data),
		ExtraPetSlots = ownsPass(player, "ExtraPetSlots"),
		RebirthTokens = data.RebirthTokens,
		PendingTokens = data.PendingTokens,
		Upgrades = data.Upgrades,
	})
end

-- Throwing ------------------------------------------------------------------

local lastThrow: { [Player]: number } = {}
-- One throw at a time: a new throw is only allowed once the last one stopped.
local activeThrow: { [Player]: boolean } = {}

local function throw(player: Player, charge: any)
	local data = PlayerData.Get(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not data or not character or not root or not humanoid or humanoid.Health <= 0 then
		return
	end

	local now = os.clock()
	if activeThrow[player] or now - (lastThrow[player] or 0) < Config.ThrowCooldown then
		return
	end
	lastThrow[player] = now
	activeThrow[player] = true

	-- Never trust the client's number: clamp it.
	local meter = if type(charge) == "number" and charge == charge then math.clamp(charge, 0, 1) else 0
	local perfect = meter >= Config.PerfectThreshold
	local power = Config.MinPower + (1 - Config.MinPower) * meter
	if perfect then
		power *= Config.PerfectSpeedBonus
	end

	local item = Config.GetThrowable(data.Equipped) or Config.Throwables[1]
	-- Always straight down the field (it runs along -Z), whichever way the
	-- player is facing, so throws can't fly off the side of the map.
	local flat = Vector3.new(0, 0, -1)
	-- Always launched from the throw line, so the distance signs are exact.
	local origin = Vector3.new(root.Position.X, root.Position.Y + 2, Config.ThrowLineZ)

	local ball = Instance.new("Part")
	ball.Name = player.Name .. "_" .. item.Id
	ball.Shape = item.Shape
	ball.Size = Vector3.one * item.Size
	ball.Color = item.Color
	ball.Material = item.Material or Enum.Material.SmoothPlastic
	ball.CanQuery = false
	ball.CustomPhysicalProperties = PhysicalProperties.new(2, Config.RollFriction, Config.Bounciness, 10, 10)
	ball.CollisionGroup = World.ProjectileGroup
	ball.CFrame = CFrame.new(origin)
	-- Make it look like the real object (extra weightless parts glued on).
	ThrowableLooks.Dress(ball, item, true)

	-- A colorful trail behind the throw that everyone can see.
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, item.Size / 2, 0)
	a0.Parent = ball
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -item.Size / 2, 0)
	a1.Parent = ball
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.6
	trail.LightEmission = 0.6
	trail.FaceCamera = true
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.Color = if perfect
		then ColorSequence.new(Config.Theme.Yellow, Config.Theme.Pink)
		else ColorSequence.new(Config.Theme.White, item.Color)
	trail.Parent = ball
	ball:SetAttribute("OwnerId", player.UserId)
	ball:SetAttribute("Perfect", perfect)
	ball.Parent = projectiles
	player.ReplicationFocus = ball -- load the world around the ball, not just the player
	ball:SetNetworkOwner(nil) -- the server simulates it, so clients can't fake a landing

	-- How far this throw should go in total: as far as a normal arc at
	-- LaunchAngle would. Instead of that tall arc, it flies low and flat
	-- (lighter gravity while in the air), then bounces forward and rolls.
	local speed = Config.LaunchSpeed(data.StrengthLevel)
		* Config.RebirthPowerMultiplier(data.Rebirths)
		* (1 + Config.UpgradeValue("Power", data.Upgrades.Power))
		* power
	local g = Workspace.Gravity
	local total = Config.ThrowDistance(speed, g)
	local flight = total * Config.FlightShare
	-- A gentle, slow arch: higher for longer throws, but never so high you
	-- lose sight of the map.
	local flightTime = math.clamp(1.5 + math.sqrt(flight) / 12, 2, Config.MaxFlightTime)
	local height = math.clamp(math.min(flight * 0.15, 20 + math.sqrt(flight)), 3, Config.MaxFlightHeight)
	local airGravity = 8 * height / (flightTime * flightTime)
	local forwardSpeed = flight / flightTime

	-- Bounces: each keeps 75% of the forward speed and gets lower. The first
	-- bounce height is picked so the bounces cover BounceShare of the distance.
	local KEEP, LOWER = 0.75, 0.45
	local per = 0 -- bounce distance per sqrt(stud) of first-bounce height
	for i = 1, Config.Bounces do
		per += forwardSpeed * KEEP ^ i * 2 * math.sqrt(2 * g * LOWER ^ (i - 1)) / g
	end
	local firstBounce = math.clamp((total * Config.BounceShare / per) ^ 2, 0.5, 14)
	local bounceDistance = per * math.sqrt(firstBounce)
	-- The roll: slow down evenly so it stops after the rest of the distance.
	local rollSpeed = forwardSpeed * KEEP ^ Config.Bounces
	local rollDistance = math.max(total - flight - bounceDistance, 1)
	local rollSlowdown = rollSpeed * rollSpeed / (2 * rollDistance)

	local lift = Instance.new("VectorForce")
	lift.RelativeTo = Enum.ActuatorRelativeTo.World
	lift.ApplyAtCenterOfMass = true
	lift.Attachment0 = a0
	lift.Force = Vector3.new(0, ball.AssemblyMass * (g - airGravity), 0)
	lift.Parent = ball
	ball.AssemblyLinearVelocity = flat * forwardSpeed + Vector3.new(0, 4 * height / flightTime, 0)

	data.TotalThrows += 1
	launchedRemote:FireClient(player, perfect)

	-- The throw has three stages: flying, then bouncing/rolling after it
	-- first hits the ground, then scored once it has (nearly) stopped.
	-- Distance is measured where it stops, so the roll counts.
	local scored = false
	local landedAt: number? = nil
	local rollConnection: RBXScriptConnection? = nil

	local function score()
		if scored then
			return
		end
		scored = true
		activeThrow[player] = nil
		if player.ReplicationFocus == ball then
			player.ReplicationFocus = nil
		end
		if rollConnection then
			rollConnection:Disconnect()
		end
		local stopped = ball.Position
		local distance = math.clamp(Config.ThrowLineZ - stopped.Z, 0, Config.FieldLength)
		local bonus = if perfect then Config.PerfectCoinBonus else 1
		local coins = math.floor(distance * Config.CoinsPerStud * item.Multiplier * coinMultiplier(player) * bonus)
		local current = PlayerData.Get(player)
		if current then
			current.Coins += coins
			local newBest = distance > current.BestThrow and current.TotalThrows > 1
			if distance > current.BestThrow then
				current.BestThrow = distance
				if not Config.StudioTesting(RunService:IsStudio()) then
					Leaderboard.Submit(player, distance)
				end
			end
			-- Rebirth Tokens from playing: new distance milestones and PERFECT throws.
			local tokens = 0
			local mark = math.floor(current.BestThrow / Config.TokenRewards.MilestoneStuds)
			if mark > current.TokenMilestone then
				tokens += mark - current.TokenMilestone
				current.TokenMilestone = mark
			end
			if perfect then
				current.PerfectCount += 1
				if current.PerfectCount % Config.TokenRewards.PerfectsPerToken == 0 then
					tokens += 1
				end
			end
			current.PendingTokens += tokens -- collected when you rebirth
			thrownRemote:FireClient(player, {
				Distance = distance,
				Coins = coins,
				Position = stopped,
				Perfect = perfect,
				NewBest = newBest,
				Tokens = tokens,
				PerfectCount = current.PerfectCount,
			})
			pushState(player)
		end
		trail.Enabled = false
		task.delay(2.5, function()
			ball:Destroy()
		end)
	end

	-- After the first touch down: a few forward bounces, then a roll that
	-- slows down evenly until it stops.
	local bouncesDone = 0
	local lastBounce = 0
	local bounceAir = 0
	local rolling = false

	-- Rolling is slowed evenly by rollSlowdown, plus little bumps in the
	-- grass that pop it up and take some speed. Boxy things slide instead of
	-- rolling, so they drag harder.
	local round = item.Shape == Enum.PartType.Ball
	local drag = if round then 1 else 1.6
	local nextBump = 0
	local bumpRng = Random.new()

	local function startRoll()
		if rolling then
			return
		end
		rolling = true
		local v = ball.AssemblyLinearVelocity
		ball.AssemblyLinearVelocity = flat * rollSpeed + Vector3.new(0, math.min(v.Y, 0), 0)
		-- Grippier ground contact from here on.
		local grip = PhysicalProperties.new(2, if round then 0.6 else 1, 0.2, 10, 1)
		ball.CustomPhysicalProperties = grip
		for _, piece in ball:GetDescendants() do
			if piece:IsA("BasePart") and piece.CanCollide then
				piece.CustomPhysicalProperties = grip
			end
		end
		nextBump = os.clock() + bumpRng:NextNumber(0.2, 0.5)
	end

	local function onGround()
		if scored then
			return
		end
		local now = os.clock()
		if not landedAt then
			landedAt = now
			lift:Destroy()
			landedRemote:FireClient(player, ball.Position)
		elseif now - lastBounce < math.max(0.12, bounceAir * 0.5) then
			return -- still the same bounce (several pieces touching at once)
		end
		if bouncesDone < Config.Bounces then
			bouncesDone += 1
			local h = firstBounce * LOWER ^ (bouncesDone - 1)
			local up = math.sqrt(2 * g * h)
			bounceAir = 2 * up / g
			lastBounce = now
			ball.AssemblyLinearVelocity = flat * forwardSpeed * KEEP ^ bouncesDone + Vector3.new(0, up, 0)
		else
			startRoll()
		end
	end

	-- Watches the whole throw: the end of the map, falling off, and the roll.
	rollConnection = RunService.Heartbeat:Connect(function(dt)
		if scored then
			return
		end
		if not ball.Parent then
			score()
			return
		end
		local pos = ball.Position
		-- Past the finish arch or off the edge: paid right away for how far it got.
		if -pos.Z >= Config.FieldLength - 40 or pos.Y < -20 or math.abs(pos.X) > 600 then
			score()
			return
		end
		if not landedAt then
			return
		end
		local now = os.clock()
		-- The last bounce has had time to come down: it's rolling now, even
		-- if the touch was missed.
		if bouncesDone >= Config.Bounces and not rolling and now - lastBounce > bounceAir + 0.15 then
			startRoll()
		end
		local v = ball.AssemblyLinearVelocity
		local flatSpeed = Vector3.new(v.X, 0, v.Z).Magnitude
		if rolling and flatSpeed > 0 then
			local slower = math.max(0, flatSpeed - rollSlowdown * drag * dt)
			local up = v.Y
			if now >= nextBump and slower > 6 then
				-- A small bump: a little hop and a bit of lost speed.
				nextBump = now + bumpRng:NextNumber(0.25, 0.7)
				slower *= bumpRng:NextNumber(0.9, 0.96)
				up = math.max(up, bumpRng:NextNumber(4, 10) * math.min(1, slower / 60))
			end
			local scale = slower / flatSpeed
			ball.AssemblyLinearVelocity = Vector3.new(v.X * scale, up, v.Z * scale)
			ball.AssemblyAngularVelocity *= scale
			flatSpeed = slower
		end
		local rolledFor = now - (landedAt :: number)
		if rolledFor > Config.MaxRollTime or (rolling and flatSpeed < Config.StopSpeed) then
			score()
		end
	end)

	-- Give it a moment to leave the hand before counting touches.
	task.delay(0.15, function()
		if scored or not ball.Parent then
			return
		end
		local function onTouched(hit: BasePart)
			local model = hit:FindFirstAncestorOfClass("Model")
			if hit:IsDescendantOf(character) or hit:IsDescendantOf(projectiles) or (model and model:FindFirstChildOfClass("Humanoid")) then
				return
			end
			onGround()
		end
		-- Any solid piece of the object hitting the ground counts as landing.
		ball.Touched:Connect(onTouched)
		for _, piece in ball:GetDescendants() do
			if piece:IsA("BasePart") and piece.CanTouch then
				piece.Touched:Connect(onTouched)
			end
		end
	end)
	-- Safety net in case it never touches anything.
	-- (Always runs, so a lost throw can never block the next one.)
	task.delay(Config.FlightTimeout + Config.MaxRollTime, score)
end

-- Shop ------------------------------------------------------------------------

local function buyStrength(player: Player)
	local data = PlayerData.Get(player)
	if not data or data.StrengthLevel >= Config.Strength.MaxLevel then
		return
	end
	local cost = Config.StrengthCost(data.StrengthLevel)
	if data.Coins < cost then
		return
	end
	data.Coins -= cost
	data.StrengthLevel += 1
	pushState(player)
end

local function buyOrEquip(player: Player, id: any)
	local data = PlayerData.Get(player)
	if not data or type(id) ~= "string" then
		return
	end
	local item = Config.GetThrowable(id)
	if not item then
		return
	end
	if not data.Owned[id] then
		if data.Coins < item.Price or data.BestThrow < (item.Unlock or 0) then
			return
		end
		data.Coins -= item.Price
		data.Owned[id] = true
		data.Discovered[id] = true
	end
	data.Equipped = id
	pushState(player)
end

-- Rebirth: start over (coins, strength, throwables) for a permanent boost.
local function rebirth(player: Player)
	local data = PlayerData.Get(player)
	if not data or activeThrow[player] then
		return
	end
	if data.StrengthLevel < Config.RebirthLevel(data.Rebirths) then
		return
	end
	-- Tokens first (they depend on how far past the requirement you went).
	-- Plus everything earned while playing since the last rebirth.
	data.RebirthTokens += Config.RebirthTokens(data.Rebirths, data.StrengthLevel) + data.PendingTokens
	data.PendingTokens = 0
	data.Rebirths += 1
	data.Coins = 0
	local headStart = Config.UpgradeValue("HeadStart", data.Upgrades.HeadStart)
	data.StrengthLevel = math.clamp(1 + headStart, 1, Config.RebirthLevel(data.Rebirths) - 1)
	data.Owned = { Pebble = true }
	data.Equipped = "Pebble"
	PlayerData.Save(player)
	pushState(player)
end

local function buyUpgrade(player: Player, id: any)
	local data = PlayerData.Get(player)
	local upgrade = if type(id) == "string" then Config.GetUpgrade(id) else nil
	if not data or not upgrade then
		return
	end
	local level = data.Upgrades[upgrade.Id] or 0
	local cost = Config.UpgradeCost(upgrade, level)
	if level >= upgrade.Max or data.RebirthTokens < cost then
		return
	end
	data.RebirthTokens -= cost
	data.Upgrades[upgrade.Id] = level + 1
	pushState(player)
end

local lastCode: { [Player]: number } = {}

local function redeemCode(player: Player, text: any)
	local data = PlayerData.Get(player)
	if not data or type(text) ~= "string" or #text > 40 then
		return
	end
	if os.clock() - (lastCode[player] or 0) < 1 then
		return
	end
	lastCode[player] = os.clock()
	local name = string.upper((text:gsub("%s", "")))
	local code = Config.Codes[name]
	if not code or code.Enabled == false then
		codeRemote:FireClient(player, false, "That code doesn't exist")
		return
	end
	if code.Expires then
		local y, m, d = string.match(code.Expires, "(%d+)-(%d+)-(%d+)")
		if y and os.time() > os.time({ year = tonumber(y) :: number, month = tonumber(m) :: number, day = tonumber(d) :: number, hour = 23, min = 59 }) then
			codeRemote:FireClient(player, false, "That code has expired")
			return
		end
	end
	if data.RedeemedCodes[name] then
		codeRemote:FireClient(player, false, "You already used that code")
		return
	end
	data.RedeemedCodes[name] = true
	local parts = {}
	if code.Coins then
		local coins = Config.CoinPackAmount({ Strength = code.Coins }, data.StrengthLevel)
		data.Coins += coins
		table.insert(parts, "$" .. Config.Short(coins))
	end
	if code.Tokens then
		data.RebirthTokens += code.Tokens
		table.insert(parts, code.Tokens .. " tokens")
	end
	PlayerData.Save(player)
	codeRemote:FireClient(player, true, "Redeemed! +" .. table.concat(parts, " and +"))
	pushState(player)
end

local function claimDaily(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local ready, day = dailyInfo(data)
	if not ready then
		return
	end
	data.Coins += Config.DailyReward(data.StrengthLevel, day)
	data.PendingTokens += Config.TokenRewards.Daily[day] or 1
	data.DailyStreak = day
	data.LastDaily = os.time()
	PlayerData.Save(player)
	pushState(player)
end

-- Eggs and pets ------------------------------------------------------------------

local rng = Random.new()
local lastHatch: { [Player]: number } = {}

local function hatch(player: Player, eggId: any)
	local data = PlayerData.Get(player)
	local egg = if type(eggId) == "string" then Pets.GetEgg(eggId) else nil
	if not data or not egg then
		return
	end
	local now = os.clock()
	if now - (lastHatch[player] or 0) < 1 then
		return
	end
	if data.Coins < egg.Price or #data.Pets >= Pets.MaxStorage then
		return
	end
	lastHatch[player] = now
	data.Coins -= egg.Price
	local petId = Pets.Roll(egg, rng, Config.UpgradeValue("PetLuck", data.Upgrades.PetLuck))
	data.PetCounter += 1
	local pet = { Id = petId, Uid = data.PetCounter }
	table.insert(data.Pets, pet)
	-- Put it straight on if there's a free slot.
	local equipped = #data.EquippedPets < petSlots(player)
	if equipped then
		table.insert(data.EquippedPets, pet.Uid)
	end
	unrevealed[player] = unrevealed[player] or {}
	unrevealed[player][pet.Uid] = true
	local function reveal()
		local hidden = unrevealed[player]
		if hidden and hidden[pet.Uid] then
			hidden[pet.Uid] = nil
			local current = PlayerData.Get(player)
			if current then
				updatePetAttribute(player, current)
			end
		end
	end
	task.delay(30, reveal) -- in case the client never says it's done
	updatePetAttribute(player, data)
	hatchedRemote:FireClient(player, { Egg = egg.Id, Pet = petId, Uid = pet.Uid, Equipped = equipped })
	pushState(player)
end

local function equipPet(player: Player, uid: any)
	local data = PlayerData.Get(player)
	if not data or not findPet(data, uid) or table.find(data.EquippedPets, uid) then
		return
	end
	if #data.EquippedPets >= petSlots(player) then
		return
	end
	table.insert(data.EquippedPets, uid)
	updatePetAttribute(player, data)
	pushState(player)
end

local function unequipPet(player: Player, uid: any)
	local data = PlayerData.Get(player)
	local index = data and table.find(data.EquippedPets, uid)
	if data and index then
		table.remove(data.EquippedPets, index)
		updatePetAttribute(player, data)
		pushState(player)
	end
end

local function equipBest(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return
	end
	local sorted = table.clone(data.Pets)
	table.sort(sorted, function(a, b)
		local da, db = Pets.Get(a.Id), Pets.Get(b.Id)
		return (if da then da.Boost else 0) > (if db then db.Boost else 0)
	end)
	data.EquippedPets = {}
	for i = 1, math.min(petSlots(player), #sorted) do
		table.insert(data.EquippedPets, sorted[i].Uid)
	end
	updatePetAttribute(player, data)
	pushState(player)
end

local function deletePet(player: Player, uid: any)
	local data = PlayerData.Get(player)
	local index = data and findPet(data, uid)
	if not data or not index then
		return
	end
	table.remove(data.Pets, index)
	local eq = table.find(data.EquippedPets, uid)
	if eq then
		table.remove(data.EquippedPets, eq)
	end
	updatePetAttribute(player, data)
	pushState(player)
end

requestRemote.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
	if action == "Throw" then
		throw(player, arg)
	elseif action == "BuyStrength" then
		buyStrength(player)
	elseif action == "BuyOrEquip" then
		buyOrEquip(player, arg)
	elseif action == "Rebirth" then
		rebirth(player)
	elseif action == "RedeemCode" then
		redeemCode(player, arg)
	elseif action == "BuyUpgrade" then
		buyUpgrade(player, arg)
	elseif action == "ClaimDaily" then
		claimDaily(player)
	elseif action == "Hatch" then
		hatch(player, arg)
	elseif action == "EquipPet" then
		equipPet(player, arg)
	elseif action == "UnequipPet" then
		unequipPet(player, arg)
	elseif action == "EquipBest" then
		equipBest(player)
	elseif action == "DeletePet" then
		deletePet(player, arg)
	elseif action == "HatchSeen" then
		local hidden = unrevealed[player]
		local data = PlayerData.Get(player)
		if hidden and data and type(arg) == "number" and hidden[arg] then
			hidden[arg] = nil
			updatePetAttribute(player, data)
		end
	elseif action == "Ready" then
		pushState(player)
	end
end)

-- Coin packs: Roblox calls this after a Robux purchase and keeps retrying
-- until we say it's granted, so save first and remember the receipt.
MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local data = player and PlayerData.Get(player)
	if not player or not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(receipt.PurchaseId)
	if table.find(data.Receipts, purchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local pack = nil
	for _, p in Config.CoinPacks do
		if p.ProductId ~= 0 and p.ProductId == receipt.ProductId then
			pack = p
		end
	end
	if not pack then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	data.Coins += Config.CoinPackAmount(pack, data.StrengthLevel)
	table.insert(data.Receipts, purchaseId)
	while #data.Receipts > 50 do
		table.remove(data.Receipts, 1)
	end
	PlayerData.Save(player)
	pushState(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
	if not purchased then
		return
	end
	for name, id in Config.GamePasses :: any do
		if id == passId then
			passCache[player] = passCache[player] or {}
			passCache[player][name] = true
		end
	end
	local data = PlayerData.Get(player)
	if data then
		updatePetAttribute(player, data)
	end
	pushState(player)
end)

-- Joining and leaving ---------------------------------------------------------

local function onPlayerAdded(player: Player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = leaderstats
	local best = Instance.new("IntValue")
	best.Name = "Best"
	best.Parent = leaderstats
	local rebirthStat = Instance.new("IntValue")
	rebirthStat.Name = "Rebirths"
	rebirthStat.Parent = leaderstats
	leaderstats.Parent = player

	local data = PlayerData.Load(player)
	if RunService:IsStudio() and Config.StudioTestCoins > 0 and data.Coins < Config.StudioTestCoins then
		data.Coins = Config.StudioTestCoins
	end
	if Config.StudioTesting(RunService:IsStudio()) then
		Leaderboard.Remove(player) -- clear any test scores off the real board
	end
	if RunService:IsStudio() and data.StrengthLevel < Config.StudioStrength then
		data.StrengthLevel = math.min(Config.StudioStrength, Config.Strength.MaxLevel)
	end
	if RunService:IsStudio() and Config.StudioMaxOut then
		-- Everything at its best, to see the end game. Studio only.
		data.Coins = 1e18
		data.StrengthLevel = Config.Strength.MaxLevel
		data.Rebirths = math.floor((Config.Strength.MaxLevel - Config.Rebirth.BaseLevel) / Config.Rebirth.LevelPerRebirth) + 1
		for _, item in Config.Throwables do
			data.Owned[item.Id] = true
			data.Discovered[item.Id] = true
		end
		data.Equipped = Config.Throwables[#Config.Throwables].Id
		for _, u in Config.Upgrades do
			data.Upgrades[u.Id] = u.Max
		end
		data.RebirthTokens = 999
		-- One of every pet, plus a full team of the best one, all following you.
		local best = Pets.List[1]
		for _, def in Pets.List do
			if def.Boost > best.Boost then
				best = def
			end
		end
		data.Pets = {}
		data.EquippedPets = {}
		local function give(id: string): number
			data.PetCounter += 1
			table.insert(data.Pets, { Id = id, Uid = data.PetCounter })
			return data.PetCounter
		end
		for _ = 1, Pets.BaseSlots + Pets.ExtraSlotsFromPass do
			table.insert(data.EquippedPets, give(best.Id))
		end
		for _, def in Pets.List do
			if def.Id ~= best.Id then
				give(def.Id)
			end
		end
	end
	if player.Parent then
		updatePetAttribute(player, data)
		pushState(player)
	else
		PlayerData.Release(player)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	unrevealed[player] = nil
	PlayerData.Release(player)
	lastThrow[player] = nil
	activeThrow[player] = nil
	lastHatch[player] = nil
	lastCode[player] = nil
	passCache[player] = nil
end)

game:BindToClose(function()
	PlayerData.SaveAll()
	task.wait(2)
end)

task.spawn(function()
	while true do
		task.wait(Config.AutosaveInterval)
		PlayerData.SaveAll()
	end
end)
