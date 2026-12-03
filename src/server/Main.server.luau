--!strict
-- Server entry point: sets up remotes, player data, throwing and the shop.
-- The server decides everything that affects coins, so exploiters can't
-- simply tell it "give me a million coins".

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerData = require(script.Parent.PlayerData)
local World = require(script.Parent.World)

World.Build()

-- Remotes -----------------------------------------------------------------
-- Request: client -> server, (action: string, arg: any)
-- State:   server -> client, full snapshot of that player's progress
-- Thrown:  server -> client, result of a throw (distance, coins)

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
remotes.Parent = ReplicatedStorage

local projectiles = Instance.new("Folder")
projectiles.Name = "Projectiles"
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
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
	end)
	local result = ok and owns == true
	passCache[player] = passCache[player] or {}
	passCache[player][passName] = result
	return result
end

local function coinMultiplier(player: Player): number
	local m = 1
	if ownsPass(player, "DoubleCoins") then
		m *= Config.DoubleCoinsMultiplier
	end
	return m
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
		coins.Value = math.floor(data.Coins)
		best.Value = math.floor(data.BestThrow)
	end
	stateRemote:FireClient(player, {
		Coins = data.Coins,
		StrengthLevel = data.StrengthLevel,
		Owned = data.Owned,
		Equipped = data.Equipped,
		BestThrow = data.BestThrow,
		DoubleCoins = ownsPass(player, "DoubleCoins"),
	})
end

-- Throwing ------------------------------------------------------------------

local lastThrow: { [Player]: number } = {}

local function throw(player: Player, charge: any)
	local data = PlayerData.Get(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not data or not character or not root or not humanoid or humanoid.Health <= 0 then
		return
	end

	local now = os.clock()
	if now - (lastThrow[player] or 0) < Config.ThrowCooldown then
		return
	end
	lastThrow[player] = now

	-- Never trust the client's number: clamp it.
	local power = if type(charge) == "number" and charge == charge then math.clamp(charge, 0, 1) else 0
	power = Config.MinPower + (1 - Config.MinPower) * power

	local item = Config.GetThrowable(data.Equipped) or Config.Throwables[1]
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local angle = math.rad(Config.LaunchAngle)
	local direction = flat * math.cos(angle) + Vector3.new(0, math.sin(angle), 0)
	local origin = root.Position + flat * 3 + Vector3.new(0, 2, 0)

	local ball = Instance.new("Part")
	ball.Name = player.Name .. "_" .. item.Id
	ball.Shape = item.Shape
	ball.Size = Vector3.one * item.Size
	ball.Color = item.Color
	ball.Material = Enum.Material.SmoothPlastic
	ball.CanQuery = false
	ball.CFrame = CFrame.new(origin)
	ball.Parent = projectiles
	ball:SetNetworkOwner(nil) -- the server simulates it, so clients can't fake a landing
	ball.AssemblyLinearVelocity = direction * Config.LaunchSpeed(data.StrengthLevel) * power

	data.TotalThrows += 1

	local scored = false
	local function score()
		if scored then
			return
		end
		scored = true
		local landed = ball.Position
		local distance = Vector3.new(landed.X - origin.X, 0, landed.Z - origin.Z).Magnitude
		local coins = math.floor(distance * Config.CoinsPerStud * item.Multiplier * coinMultiplier(player))
		local current = PlayerData.Get(player)
		if current then
			current.Coins += coins
			if distance > current.BestThrow then
				current.BestThrow = distance
			end
			thrownRemote:FireClient(player, { Distance = distance, Coins = coins, Position = landed })
			pushState(player)
		end
		ball.Anchored = true
		task.delay(2, function()
			ball:Destroy()
		end)
	end

	-- Give it a moment to leave the hand before counting touches.
	task.delay(0.15, function()
		if scored or not ball.Parent then
			return
		end
		ball.Touched:Connect(function(hit)
			if hit:IsDescendantOf(character) or hit:IsDescendantOf(projectiles) then
				return
			end
			score()
		end)
	end)
	task.delay(Config.FlightTimeout, function()
		if ball.Parent then
			score()
		end
	end)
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
		if data.Coins < item.Price then
			return
		end
		data.Coins -= item.Price
		data.Owned[id] = true
	end
	data.Equipped = id
	pushState(player)
end

requestRemote.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
	if action == "Throw" then
		throw(player, arg)
	elseif action == "BuyStrength" then
		buyStrength(player)
	elseif action == "BuyOrEquip" then
		buyOrEquip(player, arg)
	elseif action == "Ready" then
		pushState(player)
	end
end)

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
	leaderstats.Parent = player

	PlayerData.Load(player)
	if player.Parent then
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
	PlayerData.Release(player)
	lastThrow[player] = nil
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
