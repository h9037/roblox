--!strict
-- A big board beside the launch pad showing the top 10 best throws across
-- every server. Scores are kept in an OrderedDataStore, which (like saving)
-- only works in Studio when API access is turned on.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = Config.Theme

local Leaderboard = {}

local store: OrderedDataStore? = nil
pcall(function()
	store = DataStoreService:GetOrderedDataStore(Config.LeaderboardName)
end)

local rows: { TextLabel } = {}
local statusLabel: TextLabel? = nil
local nameCache: { [number]: string } = {}

local function nameOf(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local result = if ok and name then name else "Player"
	nameCache[userId] = result
	return result
end

local function buildBoard()
	local board = Instance.new("Part")
	board.Name = "LeaderboardBoard"
	board.Anchored = true
	board.CanCollide = true
	board.Size = Vector3.new(26, 32, 1.5)
	board.Color = Theme.Ink
	board.Material = Enum.Material.SmoothPlastic
	-- To the left of the launch pad, turned to face the players on it.
	local position = Vector3.new(-42, 17, 14)
	board.CFrame = CFrame.lookAt(position, Vector3.new(0, 17, 22))
	local frame = Instance.new("Part")
	frame.Name = "LeaderboardFrame"
	frame.Anchored = true
	frame.Size = Vector3.new(28, 34, 1)
	frame.CFrame = board.CFrame * CFrame.new(0, 0, 0.6)
	frame.Color = Theme.Yellow
	frame.Material = Enum.Material.Neon
	frame.Parent = board

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	gui.Parent = board

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 20)
	pad.PaddingLeft = UDim.new(0, 24)
	pad.PaddingRight = UDim.new(0, 24)
	pad.Parent = gui

	local function label(text: string, height: number, color: Color3, order: number): TextLabel
		local t = Instance.new("TextLabel")
		t.Size = UDim2.new(1, 0, 0, height)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = color
		t.Text = text
		t.LayoutOrder = order
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.Parent = gui
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Color = Color3.new(0, 0, 0)
		stroke.Parent = t
		return t
	end

	local title = label("TOP THROWS", 70, Theme.Yellow, 0)
	title.TextXAlignment = Enum.TextXAlignment.Center
	for i = 1, Config.LeaderboardSize do
		local color = if i == 1 then Theme.Yellow elseif i == 2 then Color3.fromRGB(220, 225, 235) elseif i == 3 then Theme.Orange else Theme.White
		rows[i] = label(("%d.  -"):format(i), 44, color, i)
	end
	statusLabel = label("", 30, Color3.fromRGB(180, 180, 200), 99)
	board.Parent = Workspace
end

local function refresh()
	if not store then
		if statusLabel then
			statusLabel.Text = "Leaderboard offline (turn on API access in Studio)"
		end
		return
	end
	local ok, pages = pcall(function()
		return (store :: OrderedDataStore):GetSortedAsync(false, Config.LeaderboardSize)
	end)
	if not ok then
		if statusLabel then
			statusLabel.Text = "Leaderboard offline (turn on API access in Studio)"
		end
		return
	end
	local entries = (pages :: DataStorePages):GetCurrentPage()
	for i = 1, Config.LeaderboardSize do
		local entry = entries[i]
		if entry then
			local userId = tonumber(string.match(entry.key, "%d+")) or 0
			rows[i].Text = ("%d.  %s   %s studs"):format(i, nameOf(userId), tostring(entry.value))
		else
			rows[i].Text = ("%d.  -"):format(i)
		end
	end
	if statusLabel then
		statusLabel.Text = "Updates every minute"
	end
end

-- Record a player's best throw (only ever goes up).
function Leaderboard.Submit(player: Player, best: number)
	if not store then
		return
	end
	local value = math.floor(best)
	task.spawn(function()
		pcall(function()
			(store :: OrderedDataStore):UpdateAsync("u_" .. player.UserId, function(old)
				if type(old) == "number" and old >= value then
					return nil -- keep the old, higher score
				end
				return value
			end)
		end)
	end)
end

-- Take a player off the board (used for Studio test runs, so maxed-out
-- test scores never show up for real players).
function Leaderboard.Remove(player: Player)
	if not store then
		return
	end
	task.spawn(function()
		pcall(function()
			(store :: OrderedDataStore):RemoveAsync("u_" .. player.UserId)
		end)
	end)
end

function Leaderboard.Start()
	buildBoard()
	task.spawn(function()
		while true do
			refresh()
			task.wait(Config.LeaderboardRefresh)
		end
	end)
end

return Leaderboard
