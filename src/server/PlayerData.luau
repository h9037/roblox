--!strict
-- Loads, holds and saves each player's progress.
-- In Studio, saving only works if you turn on
-- Game Settings > Security > "Enable Studio Access to API Services".

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

export type Data = {
	Coins: number,
	StrengthLevel: number,
	Owned: { [string]: boolean },
	Equipped: string,
	BestThrow: number,
	TotalThrows: number,
	Rebirths: number,
	Discovered: { [string]: boolean }, -- throwables ever bought (stay revealed after rebirth)
	LastDaily: number, -- os.time() of the last daily reward claim
	DailyStreak: number, -- how many days in a row (1-7, then loops)
	Pets: { Pet }, -- every pet owned (kept through rebirth)
	EquippedPets: { number }, -- Uids of the pets following you
	PetCounter: number, -- gives each new pet a unique Uid
	Receipts: { string }, -- recent Robux purchase ids, so one is never granted twice
	RebirthTokens: number, -- spent on permanent upgrades
	Upgrades: { [string]: number }, -- upgrade id -> level
	RedeemedCodes: { [string]: boolean },
	PerfectCount: number, -- lifetime PERFECT throws (every 20 = 1 token)
	TokenMilestone: number, -- highest 1,000-stud mark already paid out
	PendingTokens: number, -- earned while playing; paid out on the next rebirth
}

export type Pet = { Id: string, Uid: number }

local Pets = require(ReplicatedStorage.Shared.Pets)

local PlayerData = {}

local store: DataStore? = nil
local ok, result = pcall(function()
	return DataStoreService:GetDataStore(Config.DataStoreName)
end)
if ok then
	store = result
else
	warn("[PlayerData] DataStore unavailable, progress will not save:", result)
end

local cache: { [Player]: Data } = {}

local function defaultData(): Data
	return {
		Coins = 0,
		StrengthLevel = 1,
		Owned = { Pebble = true },
		Equipped = "Pebble",
		BestThrow = 0,
		TotalThrows = 0,
		Rebirths = 0,
		Discovered = { Pebble = true },
		LastDaily = 0,
		DailyStreak = 0,
		Pets = {},
		EquippedPets = {},
		PetCounter = 0,
		Receipts = {},
		RebirthTokens = 0,
		Upgrades = {},
		RedeemedCodes = {},
		PerfectCount = 0,
		TokenMilestone = 0,
		PendingTokens = 0,
	}
end

-- Fill in any fields missing from older saves so new features never crash.
local function reconcile(saved: any): Data
	local data = defaultData()
	if type(saved) ~= "table" then
		return data
	end
	for key, value in saved do
		if (data :: any)[key] ~= nil and typeof(value) == typeof((data :: any)[key]) then
			(data :: any)[key] = value
		end
	end
	data.Owned.Pebble = true
	for id in data.Owned do
		data.Discovered[id] = true
	end
	-- Drop any pets that no longer exist, and equipped Uids we don't own.
	local pets: { Pet } = {}
	local owned: { [number]: boolean } = {}
	for _, pet in data.Pets do
		if type(pet) == "table" and type(pet.Id) == "string" and type(pet.Uid) == "number" and Pets.Get(pet.Id) then
			table.insert(pets, { Id = pet.Id, Uid = pet.Uid })
			owned[pet.Uid] = true
			data.PetCounter = math.max(data.PetCounter, pet.Uid)
		end
	end
	data.Pets = pets
	local equipped: { number } = {}
	for _, uid in data.EquippedPets do
		if owned[uid] and not table.find(equipped, uid) then
			table.insert(equipped, uid)
		end
	end
	data.EquippedPets = equipped
	if not data.Owned[data.Equipped] or not Config.GetThrowable(data.Equipped) then
		data.Equipped = "Pebble"
	end
	return data
end

local function key(player: Player): string
	return "u_" .. player.UserId
end

function PlayerData.Load(player: Player): Data
	local saved = nil
	local fresh = RunService:IsStudio() and (Config.StudioFreshStart or Config.StudioMaxOut)
	if store and not fresh then
		for attempt = 1, 3 do
			local success, value = pcall(function()
				return (store :: DataStore):GetAsync(key(player))
			end)
			if success then
				saved = value
				break
			end
			if tostring(value):find("Studio") then
				-- API access is off in Studio: don't keep retrying, just play without saving.
				warn("[PlayerData] Studio API access is off, progress will not save this session.")
				store = nil
				break
			end
			warn(("[PlayerData] Load failed for %s (try %d): %s"):format(player.Name, attempt, tostring(value)))
			task.wait(attempt)
		end
	end
	local data = reconcile(saved)
	if saved == nil then
		-- Brand new player: the first daily gift unlocks tomorrow, not today.
		data.LastDaily = os.time()
	end
	cache[player] = data
	return data
end

function PlayerData.Get(player: Player): Data?
	return cache[player]
end

function PlayerData.Save(player: Player)
	local data = cache[player]
	if not data or not store then
		return
	end
	local success, err = pcall(function()
		(store :: DataStore):SetAsync(key(player), data, { player.UserId })
	end)
	if not success then
		warn(("[PlayerData] Save failed for %s: %s"):format(player.Name, tostring(err)))
	end
end

function PlayerData.Release(player: Player)
	PlayerData.Save(player)
	cache[player] = nil
end

function PlayerData.SaveAll()
	for player in cache do
		task.spawn(PlayerData.Save, player)
	end
end

return PlayerData
