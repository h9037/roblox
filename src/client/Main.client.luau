--!strict
-- Client entry point: the on-screen UI and the throw controls.
-- PC: hold the left mouse button, let go when the swinging meter is in the
-- PERFECT zone. Phone/tablet: same thing with the big THROW button.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Ui = require(script.Parent.Ui)
local Effects = require(script.Parent.Effects)
local ThrowableLooks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ThrowableLooks"))
local PetUi = require(script.Parent.PetUi)
local Pets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pets"))
local Theme = Config.Theme
local make = Ui.make

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local requestRemote = remotes:WaitForChild("Request") :: RemoteEvent
local stateRemote = remotes:WaitForChild("State") :: RemoteEvent
local thrownRemote = remotes:WaitForChild("Thrown") :: RemoteEvent
local launchedRemote = remotes:WaitForChild("Launched") :: RemoteEvent
local landedRemote = remotes:WaitForChild("Landed") :: RemoteEvent
local hatchedRemote = remotes:WaitForChild("Hatched") :: RemoteEvent

local player = Players.LocalPlayer
local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local state = {
	Coins = 0,
	StrengthLevel = 1,
	Owned = { Pebble = true } :: { [string]: boolean },
	Equipped = "Pebble",
	BestThrow = 0,
	TotalThrows = 0,
	DoubleCoins = false,
	AutoThrow = false,
	Rebirths = 0,
	Discovered = { Pebble = true } :: { [string]: boolean },
	DailyReady = false,
	DailyDay = 1,
	DailyReward = 0,
	DailyWait = 0,
	Pets = {} :: { { Id: string, Uid: number } },
	EquippedPets = {} :: { number },
	PetSlots = Pets.BaseSlots,
	PetBoost = 0,
	ExtraPetSlots = false,
	RebirthTokens = 0,
	PendingTokens = 0,
	Upgrades = {} :: { [string]: number },
}

local showBanner: (string, Color3) -> () -- defined further down
local refreshPanels: () -> () -- defined further down

-- Screen ---------------------------------------------------------------------------

local gui = make("ScreenGui", {
	Name = "GameUI",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

-- Coin counter (top middle)
local coinPill = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 50),
	Size = UDim2.fromOffset(250, 60),
	BackgroundColor3 = Theme.White,
	Parent = gui,
}, { Ui.corner(30), Ui.stroke(4), Ui.gradient(Theme.Yellow) })
make("TextLabel", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, -14, 0.5, 0),
	Size = UDim2.fromOffset(72, 72),
	BackgroundColor3 = Theme.White,
	Text = "$",
	Font = Ui.Font,
	TextScaled = true,
	TextColor3 = Theme.White,
	Parent = coinPill,
}, { Ui.corner(36), Ui.stroke(4), Ui.gradient(Theme.Orange), Ui.textStroke(3), Ui.padding(10) })
local coinText = make("TextLabel", {
	Position = UDim2.fromOffset(62, 6),
	Size = UDim2.new(1, -76, 1, -12),
	BackgroundTransparency = 1,
	Font = Ui.Font,
	TextScaled = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Theme.White,
	Text = "0",
	Parent = coinPill,
}, { Ui.textStroke(3) })
local bestText = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 116),
	Size = UDim2.fromOffset(220, 26),
	BackgroundTransparency = 1,
	Font = Ui.Font,
	TextScaled = true,
	TextColor3 = Theme.White,
	Text = "Best: 0 studs",
	Parent = gui,
}, { Ui.textStroke(2.5) })

-- Left menu
-- A 2-column grid in the lower left, below where the chat window opens.
local menuCell = if isTouch then 64 else 84
local menu = make("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 16, 1, -16),
	Size = UDim2.fromOffset(menuCell * 2 + 8, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	make("UIGridLayout", { CellSize = UDim2.fromOffset(menuCell, menuCell), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local menuSize = UDim2.fromOffset(menuCell, menuCell)
local shopButton = Ui.button({ Text = "SHOP", Color = Theme.Blue, Size = menuSize, Parent = menu, LayoutOrder = 2 })
local passButton = Ui.button({ Text = "2x\nCOINS", Color = Theme.Purple, Size = menuSize, Parent = menu, LayoutOrder = 6 })
passButton.Visible = Config.GamePasses.DoubleCoins ~= 0
local autoButton = Ui.button({ Text = "AUTO\nTHROW", Color = Theme.Orange, Size = menuSize, Parent = menu, LayoutOrder = 5 })
local rebirthButton = Ui.button({ Text = "RE-\nBIRTH", Color = Theme.Pink, Size = menuSize, Parent = menu, LayoutOrder = 3 })
local dailyButton = Ui.button({ Text = "DAILY\nGIFT", Color = Theme.Green, Size = menuSize, Parent = menu, LayoutOrder = 1 })
local codesButton = Ui.button({ Text = "CODES", Color = Color3.fromRGB(60, 190, 200), Size = UDim2.new(1, 0, 0, 64), LayoutOrder = 4 })

-- Settings gear (in the left menu): opens a window with the music and
-- sound switches and the codes button.
local gearButton = Ui.button({ Text = "", Color = Color3.fromRGB(120, 130, 155), Size = menuSize, Parent = menu, LayoutOrder = 4 })
do
	-- The gear: four bars crossing make eight teeth, a wheel on top, a hole in the middle.
	local white = Theme.White
	for i = 0, 3 do
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.22, 0.95),
			Rotation = i * 45,
			BackgroundColor3 = white,
			BorderSizePixel = 0,
			Parent = gearButton,
		}, { Ui.corner(3) })
	end
	make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.7, 0.7),
		BackgroundColor3 = white,
		BorderSizePixel = 0,
		Parent = gearButton,
	}, { make("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.3, 0.3),
		BackgroundColor3 = Color3.fromRGB(95, 105, 130),
		BorderSizePixel = 0,
		Parent = gearButton,
	}, { make("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
end
local musicButton = Ui.button({ Text = "MUSIC ON", Color = Theme.Blue, Size = UDim2.new(1, 0, 0, 64), LayoutOrder = 1 })
local sfxButton = Ui.button({ Text = "SFX ON", Color = Theme.Blue, Size = UDim2.new(1, 0, 0, 64), LayoutOrder = 3 })
local music = make("Sound", {
	Name = "Music",
	Looped = false,
	Volume = Config.Music.Volume,
	Parent = game:GetService("SoundService"),
})
-- Plays the tracks in a shuffled order, reshuffling after each full round.
local tracks = Config.Music.Tracks
local order: { string } = {}
local musicOn = true
local function nextTrack()
	if #tracks == 0 then
		return
	end
	if #order == 0 then
		order = table.clone(tracks)
		for i = #order, 2, -1 do
			local j = math.random(i)
			order[i], order[j] = order[j], order[i]
		end
		-- Don't play the same song twice in a row across rounds.
		if #order > 1 and order[1] == music.SoundId then
			order[1], order[#order] = order[#order], order[1]
		end
	end
	music.SoundId = table.remove(order, 1) :: string
	music.TimePosition = 0
	if musicOn then
		music:Play()
	end
end
music.Ended:Connect(nextTrack)
if #tracks > 0 then
	nextTrack()
else
	musicButton.Visible = false -- no tracks chosen yet (hides the music row)
end
musicButton.Activated:Connect(function()
	musicOn = not musicOn
	if musicOn then
		music:Resume()
	else
		music:Pause()
	end
	musicButton.Text = if musicOn then "MUSIC ON" else "MUSIC OFF"
	Ui.setButtonColor(musicButton, if musicOn then Theme.Blue else Color3.fromRGB(130, 140, 150))
end)
sfxButton.Activated:Connect(function()
	Effects.soundsOn = not Effects.soundsOn
	Effects.sound("Click")
	sfxButton.Text = if Effects.soundsOn then "SFX ON" else "SFX OFF"
	Ui.setButtonColor(sfxButton, if Effects.soundsOn then Theme.Blue else Color3.fromRGB(130, 140, 150))
end)
autoButton.Visible = Config.GamePasses.AutoThrow ~= 0
local autoOn = false

-- Right menu: eggs and pets in the lower right, mirroring the left menu.
-- (On phones it sits above the big THROW button.)
local petMenu = make("Frame", {
	AnchorPoint = Vector2.new(1, 1),
	Position = if isTouch then UDim2.new(1, -16, 1, -240) else UDim2.new(1, -16, 1, -16),
	Size = UDim2.fromOffset(menuCell * 2 + 8, menuCell),
	BackgroundTransparency = 1,
	Parent = gui,
}, {
	make("UIGridLayout", { CellSize = UDim2.fromOffset(menuCell, menuCell), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local petMenuSize = menuSize
local eggsButton = Ui.button({ Text = "EGGS", Color = Theme.Orange, Size = petMenuSize, Parent = petMenu, LayoutOrder = 1 })
local petsButton = Ui.button({ Text = "PETS", Color = Theme.Purple, Size = petMenuSize, Parent = petMenu, LayoutOrder = 2 })

-- Upgrade button (bottom middle)
local upgradeButton = Ui.button({
	Text = "",
	Color = Theme.Green,
	Size = UDim2.fromOffset(if isTouch then 230 else 300, if isTouch then 70 else 82),
	Parent = gui,
})
upgradeButton.AnchorPoint = Vector2.new(0.5, 1)
upgradeButton.Position = UDim2.new(0.5, if isTouch then -70 else 0, 1, -18)
upgradeButton.TextScaled = true
local upgradeBadge = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(1, -6, 0, 6),
	Size = UDim2.fromOffset(34, 34),
	BackgroundColor3 = Theme.White,
	Text = "!",
	Font = Ui.Font,
	TextScaled = true,
	TextColor3 = Theme.White,
	ZIndex = 3,
	Parent = upgradeButton,
}, { Ui.corner(17), Ui.stroke(3), Ui.gradient(Theme.Pink), Ui.textStroke(2), Ui.padding(4) })

-- The same "!" badge on the Shop button when a new throwable is affordable.
local shopBadge = upgradeBadge:Clone()
shopBadge.Visible = false
shopBadge.Parent = shopButton
local rebirthBadge = upgradeBadge:Clone()
rebirthBadge.Visible = false
rebirthBadge.Parent = rebirthButton
local dailyBadge = upgradeBadge:Clone()
dailyBadge.Visible = false
dailyBadge.Parent = dailyButton

-- Rebirth count under the best throw.
local rebirthText = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 144),
	Size = UDim2.fromOffset(260, 22),
	BackgroundTransparency = 1,
	Font = Ui.Font,
	TextScaled = true,
	TextColor3 = Theme.Pink,
	Text = "",
	Parent = gui,
}, { Ui.textStroke(2.5) })

-- Mobile throw button
local throwButton = Ui.button({ Text = "THROW!", Color = Theme.Pink, Size = UDim2.fromOffset(120, 120), Parent = gui })
throwButton.AnchorPoint = Vector2.new(1, 1)
throwButton.Position = UDim2.new(1, -24, 1, -110)
throwButton.Visible = isTouch
local throwCorner = throwButton:FindFirstChildOfClass("UICorner")
if throwCorner then
	throwCorner.CornerRadius = UDim.new(1, 0)
end

-- Power meter: a bar with a swinging needle and a PERFECT zone at the top end.
local meter = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, if isTouch then -152 else -168), -- sits above the hint/status text
	Size = UDim2.fromOffset(380, 34),
	BackgroundColor3 = Theme.Ink,
	Visible = false,
	Parent = gui,
}, { Ui.corner(17), Ui.stroke(4) })
make("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Theme.White,
	Parent = meter,
}, {
	Ui.corner(17),
	make("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Theme.Blue),
			ColorSequenceKeypoint.new(0.5, Theme.Green),
			ColorSequenceKeypoint.new(Config.PerfectThreshold - 0.001, Theme.Orange),
			ColorSequenceKeypoint.new(Config.PerfectThreshold, Theme.Yellow),
			ColorSequenceKeypoint.new(1, Theme.Yellow),
		}),
	}),
})
make("TextLabel", {
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, 0, 0, -4),
	Size = UDim2.fromOffset(110, 26),
	BackgroundTransparency = 1,
	Font = Ui.Font,
	TextScaled = true,
	TextColor3 = Theme.Yellow,
	Text = "PERFECT",
	Parent = meter,
}, { Ui.textStroke(3) })
local needle = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0, 0.5),
	Size = UDim2.new(0, 10, 1, 18),
	BackgroundColor3 = Theme.White,
	ZIndex = 2,
	Parent = meter,
}, { Ui.corner(5), Ui.stroke(3) })

local hint = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, if isTouch then -100 else -116),
	Size = UDim2.fromOffset(440, 36),
	BackgroundTransparency = 1,
	Font = Ui.Font,
	TextScaled = true,
	TextColor3 = Theme.White,
	Text = if isTouch then "Hold THROW, let go in the yellow!" else "Hold click, let go in the yellow!",
	Parent = gui,
}, { Ui.textStroke(3) })

-- Center banner for PERFECT! and NEW BEST!
local banner = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.3),
	Size = UDim2.fromOffset(520, 90),
	BackgroundTransparency = 1,
	Font = Ui.Font,
	TextScaled = true,
	TextColor3 = Theme.Yellow,
	Text = "",
	Visible = false,
	ZIndex = 10,
	Parent = gui,
}, { Ui.textStroke(5) })

-- Shop window ------------------------------------------------------------------------

local shop = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(0, 560, 0.72, 0),
	BackgroundColor3 = Theme.White,
	Visible = false,
	ZIndex = 5,
	Parent = gui,
}, {
	Ui.corner(22),
	Ui.stroke(5),
	Ui.gradient(Color3.fromRGB(70, 120, 230)),
	make("UISizeConstraint", { MaxSize = Vector2.new(560, 640) }),
})
make("TextLabel", {
	Position = UDim2.fromOffset(20, 10),
	Size = UDim2.new(1, -90, 0, 50),
	BackgroundTransparency = 1,
	Font = Ui.Font,
	TextScaled = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Theme.White,
	Text = "THROWABLES",
	ZIndex = 6,
	Parent = shop,
}, { Ui.textStroke(3.5) })
local closeButton = Ui.button({ Text = "X", Color = Theme.Pink, Size = UDim2.fromOffset(52, 52), Parent = shop })
closeButton.AnchorPoint = Vector2.new(1, 0)
closeButton.Position = UDim2.new(1, -12, 0, 10)
closeButton.ZIndex = 6
local grid = make("ScrollingFrame", {
	Position = UDim2.fromOffset(14, 72),
	Size = UDim2.new(1, -28, 1, -86),
	BackgroundTransparency = 1,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 8,
	ZIndex = 6,
	Parent = shop,
}, {
	make("UIGridLayout", { CellSize = UDim2.fromOffset(160, 200), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
	Ui.padding(6),
})

-- A spinning 3D preview of each throwable inside its card.
local function preview(item: Config.Throwable, parent: Instance): ViewportFrame
	local vf = make("ViewportFrame", {
		Position = UDim2.fromOffset(20, 8),
		Size = UDim2.new(1, -40, 0, 88),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 200),
		LightDirection = Vector3.new(-1, -1, -1),
		ZIndex = 7,
		Parent = parent,
	})
	local p = Instance.new("Part")
	p.Shape = item.Shape
	p.Size = Vector3.one * item.Size
	p.Color = item.Color
	p.Material = item.Material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CFrame = CFrame.new()
	ThrowableLooks.Dress(p, item, false)
	-- Remember the real colors so the "???" silhouette can be undone.
	for _, part in { p, table.unpack(p:GetChildren()) } do
		if part:IsA("BasePart") then
			part:SetAttribute("OrigColor", part.Color)
			part:SetAttribute("OrigMaterial", part.Material.Name)
		end
	end
	ThrowableLooks.Place(p, CFrame.Angles(0.3, 0.6, 0))
	p.Parent = vf
	local d = item.Size * 2.3
	local cam = Instance.new("Camera")
	cam.CFrame = CFrame.lookAt(Vector3.new(0, d * 0.15, -d), Vector3.zero)
	cam.FieldOfView = 45
	cam.Parent = vf
	vf.CurrentCamera = cam
	return vf
end

-- Throwables you haven't bought yet show as a black "???" mystery until purchased.
type Card = { Frame: Frame, Buy: TextButton, Viewport: ViewportFrame, Name: TextLabel, Mult: TextLabel }
local cards: { [string]: Card } = {}

for i, item in Config.Throwables do
	local card = make("Frame", {
		BackgroundColor3 = Theme.White,
		LayoutOrder = i,
		ZIndex = 6,
		Parent = grid,
	}, { Ui.corner(16), Ui.stroke(3.5), Ui.gradient(Color3.fromRGB(245, 245, 255)) })
	local vf = preview(item, card)
	local nameLabel = make("TextLabel", {
		Position = UDim2.fromOffset(6, 98),
		Size = UDim2.new(1, -12, 0, 26),
		BackgroundTransparency = 1,
		Font = Ui.Font,
		TextScaled = true,
		TextColor3 = Theme.Ink,
		Text = item.Name,
		ZIndex = 7,
		Parent = card,
	})
	local multLabel = make("TextLabel", {
		Position = UDim2.fromOffset(6, 124),
		Size = UDim2.new(1, -12, 0, 20),
		BackgroundTransparency = 1,
		Font = Ui.Font,
		TextScaled = true,
		TextColor3 = Theme.Orange,
		Text = "x" .. item.Multiplier .. " coins",
		ZIndex = 7,
		Parent = card,
	})
	local buy = Ui.button({ Text = "", Color = Theme.Green, Size = UDim2.new(1, -16, 0, 44), Parent = card })
	buy.Position = UDim2.new(0, 8, 1, -52)
	buy.ZIndex = 7
	buy.Activated:Connect(function()
		if state.BestThrow < (item.Unlock or 0) and not state.Owned[item.Id] then
			Effects.sound("Error")
			Ui.shake(buy)
		elseif state.Owned[item.Id] or state.Coins >= item.Price then
			Effects.sound("Click")
			requestRemote:FireServer("BuyOrEquip", item.Id)
		else
			Effects.sound("Error")
			Ui.shake(buy)
		end
	end)
	cards[item.Id] = { Frame = card, Buy = buy, Viewport = vf, Name = nameLabel, Mult = multLabel }
end

-- Slowly spin the previews while the shop is open.
RunService.Heartbeat:Connect(function(dt)
	if not shop.Visible then
		return
	end
	for _, c in cards do
		local p = c.Viewport:FindFirstChildOfClass("Part")
		if p then
			ThrowableLooks.Place(p, p.CFrame * CFrame.Angles(0, dt * 1.2, 0))
		end
	end
end)

local allPanels: { Frame } = {}

local function openShop(open: boolean)
	if open then
		for _, p in allPanels do
			p.Visible = false -- only one window at a time
		end
		shop.Visible = true
		Ui.scaleOf(shop).Scale = 0.6
		Ui.tween(Ui.scaleOf(shop), 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	else
		Ui.tween(Ui.scaleOf(shop), 0.15, { Scale = 0.6 }).Completed:Wait()
		shop.Visible = false
	end
end

-- Pop-up panels (rebirth, daily gift) --------------------------------------------------

local function anyPanelOpen(): boolean
	for _, p in allPanels do
		if p.Visible then
			return true
		end
	end
	return false
end

local function panel(title: string, color: Color3, height: number): (Frame, Frame)
	local frame = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(500, height),
		BackgroundColor3 = Theme.White,
		Visible = false,
		ZIndex = 8,
		Parent = gui,
	}, { Ui.corner(22), Ui.stroke(5), Ui.gradient(color), make("UISizeConstraint", { MaxSize = Vector2.new(500, height) }) })
	table.insert(allPanels, frame)
	make("TextLabel", {
		Position = UDim2.fromOffset(20, 10),
		Size = UDim2.new(1, -90, 0, 50),
		BackgroundTransparency = 1,
		Font = Ui.Font,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.White,
		Text = title,
		ZIndex = 9,
		Parent = frame,
	}, { Ui.textStroke(3.5) })
	local close = Ui.button({ Text = "X", Color = Theme.Pink, Size = UDim2.fromOffset(52, 52), Parent = frame })
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -12, 0, 10)
	close.ZIndex = 9
	close.Activated:Connect(function()
		Effects.sound("Click")
		frame.Visible = false
	end)
	local body = make("Frame", {
		Position = UDim2.fromOffset(20, 72),
		Size = UDim2.new(1, -40, 1, -90),
		BackgroundTransparency = 1,
		ZIndex = 9,
		Parent = frame,
	})
	return frame, body
end

local function openPanel(frame: GuiObject)
	-- Only one window at a time: close whatever else is open.
	shop.Visible = false
	for _, p in allPanels do
		if p ~= frame then
			p.Visible = false
		end
	end
	frame.Visible = true
	-- Shrink tall windows to fit small (phone) screens.
	local screen = workspace.CurrentCamera.ViewportSize
	local w = math.max(1, frame.Size.X.Offset)
	local h = math.max(1, frame.Size.Y.Offset)
	local fit = math.min(1, (screen.Y - 30) / h, (screen.X - 20) / w)
	Ui.scaleOf(frame).Scale = 0.6 * fit
	Ui.tween(Ui.scaleOf(frame), 0.35, { Scale = fit }, Enum.EasingStyle.Back)
end

-- Menu buttons toggle: pressing the button of an open window closes it.
local function togglePanel(frame: GuiObject)
	if frame.Visible then
		frame.Visible = false
	else
		openPanel(frame)
	end
end

local function bodyText(parent: Instance, y: number, h: number, text: string): TextLabel
	return make("TextLabel", {
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, h),
		BackgroundTransparency = 1,
		Font = Ui.Font,
		TextScaled = true,
		TextWrapped = true,
		TextColor3 = Theme.White,
		Text = text,
		ZIndex = 10,
		Parent = parent,
	}, { Ui.textStroke(2.5) })
end

-- Rebirth panel
local rebirthPanel, rebirthBody = panel("REBIRTH", Color3.fromRGB(200, 60, 140), 480)
local rebirthInfo = bodyText(rebirthBody, 0, 120, "")
local rebirthNeed = bodyText(rebirthBody, 126, 36, "")
local rebirthTokens = bodyText(rebirthBody, 166, 52, "")
rebirthTokens.TextColor3 = Theme.Yellow
local upgradesOpen = Ui.button({ Text = "UPGRADES", Color = Theme.Purple, Size = UDim2.new(1, 0, 0, 60), Parent = rebirthBody })
upgradesOpen.Position = UDim2.new(0, 0, 1, -140)
upgradesOpen.ZIndex = 10

-- Upgrade shop: permanent boosts bought with Rebirth Tokens.
local upgradesPanel, upgradesBody = panel("UPGRADES", Color3.fromRGB(120, 70, 210), 130 + 88 * #Config.Upgrades)
local tokenText = bodyText(upgradesBody, 0, 30, "")
tokenText.TextColor3 = Theme.Yellow
type UpgradeRow = { Level: TextLabel, Buy: TextButton }
local upgradeRows: { [string]: UpgradeRow } = {}
for i, u in Config.Upgrades do
	local row = make("Frame", {
		Position = UDim2.fromOffset(0, 40 + (i - 1) * 88),
		Size = UDim2.new(1, 0, 0, 78),
		BackgroundColor3 = Theme.White,
		ZIndex = 10,
		Parent = upgradesBody,
	}, { Ui.corner(14), Ui.stroke(3), Ui.gradient(Color3.fromRGB(90, 60, 170)) })
	local levelText = make("TextLabel", {
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(0.62, -12, 0, 34),
		BackgroundTransparency = 1,
		Font = Ui.Font,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.White,
		Text = u.Name,
		ZIndex = 11,
		Parent = row,
	}, { Ui.textStroke(2) })
	make("TextLabel", {
		Position = UDim2.fromOffset(12, 42),
		Size = UDim2.new(0.62, -12, 0, 26),
		BackgroundTransparency = 1,
		Font = Ui.Font,
		TextScaled = true,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(220, 210, 255),
		Text = u.Desc,
		ZIndex = 11,
		Parent = row,
	}, { Ui.textStroke(1.5) })
	local buy = Ui.button({ Text = "", Color = Theme.Green, Size = UDim2.new(0.36, -8, 0, 58), Parent = row })
	buy.AnchorPoint = Vector2.new(1, 0.5)
	buy.Position = UDim2.new(1, -10, 0.5, 0)
	buy.ZIndex = 11
	buy.Activated:Connect(function()
		local level = state.Upgrades[u.Id] or 0
		if level < u.Max and state.RebirthTokens >= Config.UpgradeCost(u, level) then
			Effects.sound("Buy")
			Ui.pop(row, 0.08)
			requestRemote:FireServer("BuyUpgrade", u.Id)
		else
			Effects.sound("Error")
			Ui.shake(buy)
		end
	end)
	upgradeRows[u.Id] = { Level = levelText, Buy = buy }
end
upgradesOpen.Activated:Connect(function()
	Effects.sound("Click")
	rebirthPanel.Visible = false
	openPanel(upgradesPanel)
end)
local rebirthConfirm = Ui.button({ Text = "REBIRTH!", Color = Theme.Yellow, Size = UDim2.new(1, 0, 0, 70), Parent = rebirthBody })
rebirthConfirm.Position = UDim2.new(0, 0, 1, -70)
rebirthConfirm.ZIndex = 10

-- Daily gift panel: 7 day tiles and a claim button.
local dailyPanel, dailyBody = panel("DAILY GIFT", Color3.fromRGB(40, 170, 100), 360)
local dayRow = make("Frame", {
	Size = UDim2.new(1, 0, 0, 90),
	BackgroundTransparency = 1,
	ZIndex = 10,
	Parent = dailyBody,
}, { make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
local dayTiles: { TextLabel } = {}
for d = 1, Config.Daily.Days do
	dayTiles[d] = make("TextLabel", {
		Size = UDim2.new(1 / Config.Daily.Days, -6, 1, 0),
		BackgroundColor3 = Theme.White,
		Font = Ui.Font,
		TextScaled = true,
		TextColor3 = Theme.White,
		Text = "Day\n" .. d,
		ZIndex = 10,
		Parent = dayRow,
	}, { Ui.corner(10), Ui.stroke(3), Ui.gradient(Color3.fromRGB(120, 130, 140)), Ui.textStroke(2), Ui.padding(6) })
end
local dailyInfoText = bodyText(dailyBody, 100, 50, "")
local dailyClaim = Ui.button({ Text = "CLAIM", Color = Theme.Yellow, Size = UDim2.new(1, 0, 0, 70), Parent = dailyBody })
dailyClaim.Position = UDim2.new(0, 0, 1, -70)
dailyClaim.ZIndex = 10

-- Coin packs (Robux): a "+" on the coin counter opens them.
local hasPacks = false
for _, pack in Config.CoinPacks do
	if pack.ProductId ~= 0 then
		hasPacks = true
	end
end
local packPanel, packBody = panel("GET COINS", Color3.fromRGB(240, 170, 30), 120 + 86 * #Config.CoinPacks)
make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = packBody })
local packButtons: { TextButton } = {}
for i, pack in Config.CoinPacks do
	local b = Ui.button({ Text = "", Color = Theme.Green, Size = UDim2.new(1, 0, 0, 76), Parent = packBody, LayoutOrder = i })
	b.ZIndex = 10
	b.Visible = pack.ProductId ~= 0
	b.Activated:Connect(function()
		Effects.sound("Click")
		MarketplaceService:PromptProductPurchase(player, pack.ProductId)
	end)
	packButtons[i] = b
end
local plusButton = Ui.button({ Text = "+", Color = Theme.Green, Size = UDim2.fromOffset(46, 46), Parent = coinPill })
plusButton.AnchorPoint = Vector2.new(0, 0.5)
plusButton.Position = UDim2.new(1, 6, 0.5, 0)
plusButton.Visible = hasPacks
plusButton.Activated:Connect(function()
	Effects.sound("Click")
	togglePanel(packPanel)
end)

-- Codes panel: type a code, press REDEEM.
local codesPanel, codesBody = panel("CODES", Color3.fromRGB(40, 160, 180), 300)
local codeBox = make("TextBox", {
	Size = UDim2.new(1, 0, 0, 64),
	BackgroundColor3 = Theme.White,
	Font = Ui.Font,
	TextScaled = true,
	TextColor3 = Theme.Ink,
	PlaceholderText = "Type a code...",
	PlaceholderColor3 = Color3.fromRGB(150, 150, 170),
	Text = "",
	ClearTextOnFocus = false,
	ZIndex = 10,
	Parent = codesBody,
}, { Ui.corner(14), Ui.stroke(3), Ui.padding(10) })
local codeResult = bodyText(codesBody, 72, 34, "Follow the game for new codes!")
local redeemButton = Ui.button({ Text = "REDEEM", Color = Theme.Green, Size = UDim2.new(1, 0, 0, 64), Parent = codesBody })
redeemButton.Position = UDim2.new(0, 0, 1, -64)
redeemButton.ZIndex = 10
redeemButton.Activated:Connect(function()
	if codeBox.Text == "" then
		Effects.sound("Error")
		Ui.shake(redeemButton)
		return
	end
	Effects.sound("Click")
	requestRemote:FireServer("RedeemCode", codeBox.Text)
end)
codesButton.Activated:Connect(function()
	Effects.sound("Click")
	openPanel(codesPanel)
end)

-- Settings window: music, sound effects and codes.
local settingsPanel, settingsBody = panel("SETTINGS", Color3.fromRGB(110, 120, 150), 320)
make("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = settingsBody })
for _, b in { sfxButton, codesButton } do
	b.ZIndex = 10
	b.Parent = settingsBody
end

-- Music row: the ON/OFF button plus a dropdown arrow that opens a volume slider.
local musicRow = make("Frame", {
	Size = UDim2.new(1, 0, 0, 64),
	BackgroundTransparency = 1,
	LayoutOrder = 1,
	Visible = musicButton.Visible,
	Parent = settingsBody,
})
musicButton.Visible = true
musicButton.Size = UDim2.new(1, -76, 1, 0)
musicButton.ZIndex = 10
musicButton.Parent = musicRow
local dropButton = Ui.button({ Text = "", Color = Theme.Blue, Size = UDim2.fromOffset(64, 64), Parent = musicRow })
dropButton.AnchorPoint = Vector2.new(1, 0)
dropButton.Position = UDim2.fromScale(1, 0)
dropButton.ZIndex = 10
local chevron = make("Frame", { -- a "V" made of two bars; turns upside down when open
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(30, 30),
	BackgroundTransparency = 1,
	ZIndex = 11,
	Parent = dropButton,
})
for side = -1, 1, 2 do
	make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, side * 6, 0.5, 0),
		Size = UDim2.fromOffset(6, 20),
		Rotation = -side * 45,
		BackgroundColor3 = Theme.White,
		BorderSizePixel = 0,
		ZIndex = 11,
		Parent = chevron,
	}, { Ui.corner(3) })
end

local volumeRow = make("Frame", {
	Size = UDim2.new(1, 0, 0, 52),
	BackgroundTransparency = 1,
	LayoutOrder = 2,
	Visible = false,
	ZIndex = 10,
	Parent = settingsBody,
})
local volumeLabel = make("TextLabel", {
	Size = UDim2.new(0, 120, 1, 0),
	BackgroundTransparency = 1,
	Font = Ui.Font,
	TextScaled = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Theme.White,
	Text = "",
	ZIndex = 10,
	Parent = volumeRow,
}, { Ui.textStroke(2.5), make("UITextSizeConstraint", { MaxTextSize = 26 }) })
local track = make("Frame", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 132, 0.5, 0),
	Size = UDim2.new(1, -150, 0, 14),
	BackgroundColor3 = Color3.fromRGB(60, 65, 85),
	ZIndex = 10,
	Parent = volumeRow,
}, { Ui.corner(7), Ui.stroke(2.5) })
local fill = make("Frame", {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = Theme.Yellow,
	ZIndex = 11,
	Parent = track,
}, { Ui.corner(7) })
local knob = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0, 0.5),
	Size = UDim2.fromOffset(32, 32),
	BackgroundColor3 = Theme.White,
	ZIndex = 12,
	Parent = track,
}, { make("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Ui.stroke(3) })

local function setVolume(v: number)
	v = math.clamp(v, 0, 1)
	music.Volume = v
	fill.Size = UDim2.fromScale(v, 1)
	knob.Position = UDim2.fromScale(v, 0.5)
	volumeLabel.Text = ("VOL %d%%"):format(math.round(v * 100))
end
setVolume(Config.Music.Volume)

local dragging = false
local function dragTo(x: number)
	setVolume((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X))
end
for _, target in { track, knob } do
	target.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragTo(input.Position.X)
		end
	end)
end
UserInputService.InputChanged:Connect(function(input)
	if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		dragTo(input.Position.X)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
end)

-- Opening the dropdown makes the window taller to fit the slider.
local SETTINGS_H, SETTINGS_OPEN_H = 320, 384
dropButton.Activated:Connect(function()
	Effects.sound("Click")
	volumeRow.Visible = not volumeRow.Visible
	chevron.Rotation = if volumeRow.Visible then 180 else 0
	local h = if volumeRow.Visible then SETTINGS_OPEN_H else SETTINGS_H
	settingsPanel.Size = UDim2.fromOffset(settingsPanel.Size.X.Offset, h)
	local limit = settingsPanel:FindFirstChildOfClass("UISizeConstraint")
	if limit then
		limit.MaxSize = Vector2.new(limit.MaxSize.X, h)
	end
end)
gearButton.Activated:Connect(function()
	Effects.sound("Click")
	togglePanel(settingsPanel)
end)
local codeRemote = remotes:WaitForChild("CodeResult") :: RemoteEvent
codeRemote.OnClientEvent:Connect(function(ok: boolean, message: string)
	codeResult.Text = message
	codeResult.TextColor3 = if ok then Theme.Yellow else Color3.fromRGB(255, 140, 140)
	Ui.pop(codeResult, 0.2)
	if ok then
		codeBox.Text = ""
		Effects.sound("Buy")
		Effects.coinRain(gui, coinPill, 12)
	else
		Effects.sound("Error")
	end
end)

local function formatWait(seconds: number): string
	local h = math.floor(seconds / 3600)
	local m = math.floor((seconds % 3600) / 60)
	return if h > 0 then ("%dh %dm"):format(h, m) else ("%dm"):format(math.max(1, m))
end

refreshPanels = function()
	for i, pack in Config.CoinPacks do
		packButtons[i].Text = ("%s   +$%s"):format(pack.Name, Ui.short(Config.CoinPackAmount(pack, state.StrengthLevel)))
	end
	local need = Config.RebirthLevel(state.Rebirths)
	local nextMult = Config.RebirthCoinMultiplier(state.Rebirths + 1)
	local nextPower = math.floor((Config.RebirthPowerMultiplier(state.Rebirths + 1) - 1) * 100 + 0.5)
	rebirthInfo.Text = ("Start over with 0 coins, low strength and only the Pebble (pets and upgrades stay!).\nIn return: x%s coins and +%d%% throw power forever!"):format(tostring(nextMult), nextPower)
	local ready = state.StrengthLevel >= need
	rebirthNeed.Text = if ready then "You're ready!" else ("Needs Strength %d (you have %d)"):format(need, state.StrengthLevel)
	local tokens = Config.RebirthTokens(state.Rebirths, math.max(state.StrengthLevel, need)) + state.PendingTokens
	rebirthTokens.Text = if ready
		then ("Rebirth now for %d tokens.\nWait longer for more: +1 every %d levels!"):format(tokens, Config.Rebirth.LevelsPerToken)
		else ("Pays at least %d tokens, more the longer you wait."):format(tokens)
	upgradesOpen.Text = ("UPGRADES  (%d tokens)"):format(state.RebirthTokens)

	tokenText.Text = if state.PendingTokens > 0
		then ("You have %d tokens  (+%d at your next rebirth)"):format(state.RebirthTokens, state.PendingTokens)
		else ("You have %d Rebirth Tokens"):format(state.RebirthTokens)
	for _, u in Config.Upgrades do
		local r = upgradeRows[u.Id]
		local level = state.Upgrades[u.Id] or 0
		r.Level.Text = ("%s  %d/%d"):format(u.Name, level, u.Max)
		if level >= u.Max then
			r.Buy.Text = "MAX"
			Ui.setButtonColor(r.Buy, Theme.Blue)
		else
			local cost = Config.UpgradeCost(u, level)
			r.Buy.Text = ("%d token%s"):format(cost, if cost == 1 then "" else "s")
			Ui.setButtonColor(r.Buy, if state.RebirthTokens >= cost then Theme.Green else Color3.fromRGB(130, 140, 150))
		end
	end
	Ui.setButtonColor(rebirthConfirm, if ready then Theme.Yellow else Color3.fromRGB(130, 140, 150))

	for d, tile in dayTiles do
		local claimedToday = not state.DailyReady and d == ((state.DailyDay - 2) % Config.Daily.Days) + 1
		local color = if d == state.DailyDay and state.DailyReady then Theme.Yellow
			elseif d < state.DailyDay or claimedToday then Theme.Green
			else Color3.fromRGB(120, 130, 140)
		Ui.setButtonColor(tile, color)
	end
	if state.DailyReady then
		local dayTokens = Config.TokenRewards.Daily[state.DailyDay] or 1
		dailyInfoText.Text = ("Day %d reward: $%s + %d rebirth token%s"):format(state.DailyDay, Ui.short(state.DailyReward), dayTokens, if dayTokens == 1 then "" else "s")
		dailyClaim.Text = "CLAIM"
		Ui.setButtonColor(dailyClaim, Theme.Yellow)
	else
		dailyInfoText.Text = ("Come back in %s for day %d!"):format(formatWait(state.DailyWait), state.DailyDay)
		dailyClaim.Text = "CLAIMED"
		Ui.setButtonColor(dailyClaim, Color3.fromRGB(130, 140, 150))
	end
end

rebirthButton.Activated:Connect(function()
	Effects.sound("Click")
	togglePanel(rebirthPanel)
end)
rebirthConfirm.Activated:Connect(function()
	if state.StrengthLevel >= Config.RebirthLevel(state.Rebirths) then
		requestRemote:FireServer("Rebirth")
		rebirthPanel.Visible = false
	else
		Effects.sound("Error")
		Ui.shake(rebirthConfirm)
	end
end)
dailyButton.Activated:Connect(function()
	Effects.sound("Click")
	togglePanel(dailyPanel)
end)
dailyClaim.Activated:Connect(function()
	if state.DailyReady then
		requestRemote:FireServer("ClaimDaily")
	else
		Effects.sound("Error")
		Ui.shake(dailyClaim)
	end
end)

-- Keep everything in sync with the server -----------------------------------------------

local shownCoins = 0
local coinTarget = 0

local function refresh()
	coinTarget = state.Coins
	bestText.Text = ("Best: %s studs"):format(Ui.short(state.BestThrow))

	local level = state.StrengthLevel
	local cost = Config.StrengthCost(level)
	local maxed = level >= Config.Strength.MaxLevel
	local canAfford = not maxed and state.Coins >= cost
	upgradeButton.Text = if maxed
		then ("STRENGTH %d (MAX)"):format(level)
		else ("STRENGTH UP  Lv %d\n$%s"):format(level + 1, Ui.short(cost))
	Ui.setButtonColor(upgradeButton, if canAfford then Theme.Green else Color3.fromRGB(130, 140, 150))
	upgradeBadge.Visible = canAfford
	local canBuyThrowable = false
	for _, item in Config.Throwables do
		if not state.Owned[item.Id] and state.Coins >= item.Price and state.BestThrow >= (item.Unlock or 0) then
			canBuyThrowable = true
		end
	end
	shopBadge.Visible = canBuyThrowable

	local needLevel = Config.RebirthLevel(state.Rebirths)
	local canUpgrade = false
	for _, u in Config.Upgrades do
		local level = state.Upgrades[u.Id] or 0
		if level < u.Max and state.RebirthTokens >= Config.UpgradeCost(u, level) then
			canUpgrade = true
		end
	end
	rebirthBadge.Visible = state.StrengthLevel >= needLevel or canUpgrade
	dailyBadge.Visible = state.DailyReady
	rebirthText.Text = if state.Rebirths > 0
		then ("Rebirth %d: x%s coins"):format(state.Rebirths, tostring(Config.RebirthCoinMultiplier(state.Rebirths)))
		else ""
	refreshPanels()

	passButton.Text = if state.DoubleCoins then "2x\nOWNED" else "2x\nCOINS"
	if state.AutoThrow then
		autoButton.Text = if autoOn then "AUTO\nON" else "AUTO\nOFF"
		Ui.setButtonColor(autoButton, if autoOn then Theme.Green else Theme.Orange)
	else
		autoButton.Text = "AUTO\nTHROW"
	end

	for _, item in Config.Throwables do
		local c = cards[item.Id]
		local known = state.Owned[item.Id] == true or state.Discovered[item.Id] == true
		c.Name.Text = if known then item.Name else "???"
		c.Mult.Text = if known then "x" .. Ui.short(item.Multiplier) .. " coins" else "x?? coins"
		local model = c.Viewport:FindFirstChildOfClass("Part")
		if model then
			for _, part in { model, table.unpack(model:GetChildren()) } do
				if part:IsA("BasePart") then
					local origColor = part:GetAttribute("OrigColor") :: Color3?
					local origMat = part:GetAttribute("OrigMaterial") :: string?
					part.Color = if known then (origColor or part.Color) else Color3.fromRGB(20, 20, 30)
					part.Material = if known and origMat then (Enum.Material :: any)[origMat] else Enum.Material.SmoothPlastic
				end
			end
		end
		if state.Equipped == item.Id then
			c.Buy.Text = "EQUIPPED"
			Ui.setButtonColor(c.Buy, Theme.Blue)
		elseif state.Owned[item.Id] then
			c.Buy.Text = "EQUIP"
			Ui.setButtonColor(c.Buy, Theme.Purple)
		elseif state.BestThrow < (item.Unlock or 0) then
			-- Locked until you've thrown far enough.
			c.Buy.Text = "LOCKED: " .. Ui.short(item.Unlock or 0) .. " studs"
			Ui.setButtonColor(c.Buy, Color3.fromRGB(90, 95, 110))
		else
			c.Buy.Text = "$" .. Ui.short(item.Price)
			Ui.setButtonColor(c.Buy, if state.Coins >= item.Price then Theme.Green else Color3.fromRGB(130, 140, 150))
		end
	end
end

-- Roll the coin number up smoothly instead of jumping.
RunService.RenderStepped:Connect(function(dt)
	if math.abs(coinTarget - shownCoins) >= 1 then
		shownCoins += (coinTarget - shownCoins) * math.clamp(dt * 8, 0, 1)
		if math.abs(coinTarget - shownCoins) < 1 then
			shownCoins = coinTarget
		end
		coinText.Text = Ui.short(shownCoins)
	end
end)

-- The "!" badge bounces when an upgrade is affordable.
task.spawn(function()
	while true do
		if upgradeBadge.Visible then
			Ui.pop(upgradeBadge, 0.3)
		end
		if shopBadge.Visible then
			Ui.pop(shopBadge, 0.3)
		end
		task.wait(0.9)
	end
end)

local firstState = true
stateRemote.OnClientEvent:Connect(function(newState)
	local oldLevel, oldEquipped = state.StrengthLevel, state.Equipped
	local oldRebirths, oldDailyReady = state.Rebirths, state.DailyReady
	local oldOwned = table.clone(state.Owned)
	local oldBest = state.BestThrow
	local oldTokens = state.RebirthTokens
	for k, v in newState do
		(state :: any)[k] = v
	end
	if not firstState then
		if state.Rebirths > oldRebirths then
			Effects.sound("Rebirth")
			Effects.shake(1.5)
			task.defer(function()
				showBanner("REBIRTH " .. state.Rebirths .. "!  +" .. (state.RebirthTokens - oldTokens) .. " TOKENS", Theme.Pink)
			end)
			firstState = false
			oldLevel = state.StrengthLevel -- don't play the upgrade effect for the reset
		end
		if oldDailyReady and not state.DailyReady then
			Effects.sound("Buy")
			Effects.coinRain(gui, coinPill, 14)
			task.delay(0.6, function()
				Ui.pop(coinPill, 0.2)
			end)
		end
		if state.StrengthLevel > oldLevel then
			Effects.sound("Click")
			Ui.pop(upgradeButton, 0.2)
			Ui.pop(coinPill, 0.1)
		end
		for id in state.Owned do
			if not oldOwned[id] then
				Effects.sound("Buy")
				local bought = Config.GetThrowable(id)
				if bought then
					showBanner("YOU GOT: " .. bought.Name .. "!", Theme.Yellow)
				end
				local c = cards[id]
				if c then
					Ui.pop(c.Frame, 0.25)
				end
			end
		end
		-- Threw far enough to unlock a new throwable in the shop.
		for _, item in Config.Throwables do
			local need = item.Unlock or 0
			if need > oldBest and need <= state.BestThrow and not state.Owned[item.Id] then
				task.delay(1.8, function()
					showBanner("NEW THROWABLE UNLOCKED!", Theme.Blue)
					Effects.sound("Buy")
					Ui.pop(shopButton, 0.2)
				end)
				break
			end
		end
		if state.Equipped ~= oldEquipped and cards[state.Equipped] then
			Ui.pop(cards[state.Equipped].Frame, 0.12)
		end
	else
		shownCoins = state.Coins
		coinText.Text = Ui.short(shownCoins)
		if state.DailyReady then
			task.delay(1.5, function()
				openPanel(dailyPanel) -- greet returning players with their gift
			end)
		end
	end
	firstState = false
	refresh()
	PetUi.refresh()
end)

-- Eggs and pets ------------------------------------------------------------------------

PetUi.init({
	Gui = gui,
	State = state,
	Request = requestRemote,
	Hatched = hatchedRemote,
	Panel = panel,
	OpenPanel = openPanel,
	ShowBanner = function(text, color)
		showBanner(text, color)
	end,
	Badge = upgradeBadge,
	IsTouch = isTouch,
}, eggsButton, petsButton)

-- Buttons ------------------------------------------------------------------------------

upgradeButton.Activated:Connect(function()
	if state.StrengthLevel < Config.Strength.MaxLevel and state.Coins >= Config.StrengthCost(state.StrengthLevel) then
		requestRemote:FireServer("BuyStrength")
	else
		Effects.sound("Error")
		Ui.shake(upgradeButton)
	end
end)
shopButton.Activated:Connect(function()
	Effects.sound("Click")
	openShop(not shop.Visible)
end)
closeButton.Activated:Connect(function()
	Effects.sound("Click")
	openShop(false)
end)
autoButton.Activated:Connect(function()
	Effects.sound("Click")
	if state.AutoThrow then
		autoOn = not autoOn
		Ui.pop(autoButton, 0.15)
		refresh()
	elseif Config.GamePasses.AutoThrow ~= 0 then
		MarketplaceService:PromptGamePassPurchase(player, Config.GamePasses.AutoThrow)
	end
end)
passButton.Activated:Connect(function()
	Effects.sound("Click")
	if Config.GamePasses.DoubleCoins ~= 0 and not state.DoubleCoins then
		MarketplaceService:PromptGamePassPurchase(player, Config.GamePasses.DoubleCoins)
	end
end)

-- One throw at a time: "busy" from letting go until the throw stops.
local busy = false
local busySince = 0
local lastResult = 0

-- Banners and throw results ---------------------------------------------------------------

local bannerToken = 0
showBanner = function(text: string, color: Color3, size: number?)
	bannerToken += 1
	local token = bannerToken
	banner.Text = text
	banner.TextColor3 = color
	banner.Visible = true
	banner.Rotation = math.random(-6, 6)
	local s = Ui.scaleOf(banner)
	s.Scale = 0.3
	Ui.tween(s, 0.45, { Scale = size or 1 }, Enum.EasingStyle.Back)
	task.delay(1.3, function()
		if token == bannerToken then
			Ui.tween(s, 0.2, { Scale = 0 }).Completed:Wait()
			if token == bannerToken then
				banner.Visible = false
			end
		end
	end)
end

-- Announce once whenever a new (better) throwable becomes affordable.
local lastAnnounced = ""
task.spawn(function()
	while true do
		task.wait(0.5)
		local best = nil
		for _, item in Config.Throwables do
			if not state.Owned[item.Id] and state.Coins >= item.Price and state.BestThrow >= (item.Unlock or 0) then
				best = item
			end
		end
		if best and best.Id ~= lastAnnounced and not firstState then
			lastAnnounced = best.Id
			if not shop.Visible then
				task.wait(1.5) -- let the throw's own banners finish first
				showBanner("NEW ITEM IN THE SHOP!", Theme.Blue)
				Effects.sound("Buy")
				Ui.pop(shopButton, 0.2)
			end
		end
	end
end)

launchedRemote.OnClientEvent:Connect(function(perfect: boolean)
	Effects.sound("Throw")
	Effects.shake(if perfect then 1.2 else 0.5)
	if perfect then
		Effects.sound("Perfect")
		showBanner("PERFECT!", Theme.Yellow, 0.7)
	end
end)

-- Follow our own throws: the server tags each one with who threw it.
local projectiles = workspace:WaitForChild("Projectiles")
projectiles.ChildAdded:Connect(function(child)
	if child:IsA("BasePart") and child:GetAttribute("OwnerId") == player.UserId then
		Effects.follow(child)
	end
end)

-- First bounce: a thump and a puff of dust, then it keeps rolling.
landedRemote.OnClientEvent:Connect(function(position: Vector3)
	Effects.burst(position, false)
	Effects.shake(0.8)
	Effects.sound("Land")
end)

thrownRemote.OnClientEvent:Connect(function(result)
	busy = false
	lastResult = os.clock()
	local big = result.Perfect or result.NewBest
	Effects.stopFollow(1.2)
	Effects.burst(result.Position, big)
	Effects.shake(if big then 2 else 1)
	Effects.sound("Coins") -- paid for the throw
	Effects.popup(
		result.Position,
		"+$" .. Ui.short(result.Coins),
		("%d studs"):format(math.floor(result.Distance)),
		if result.Perfect then Theme.Yellow else Theme.Green
	)
	Effects.coinRain(gui, coinPill, math.clamp(math.floor(result.Coins / 5), 3, 14))
	task.delay(0.6, function()
		Ui.pop(coinPill, 0.15)
	end)
	if result.Tokens and result.Tokens > 0 then
		task.delay(if result.NewBest then 1.8 else 0.4, function()
			showBanner(("+%d TOKEN%s FOR YOUR NEXT REBIRTH!"):format(result.Tokens, if result.Tokens == 1 then "" else "S"), Theme.Purple)
			Effects.sound("Buy")
		end)
	end
	if result.NewBest then
		Effects.sound("NewBest")
		task.delay(0.3, function()
			showBanner("NEW BEST! " .. math.floor(result.Distance) .. " studs", Theme.Pink)
		end)
	end
	hint.Visible = false
end)

local status = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, if isTouch then -100 else -116),
	Size = UDim2.fromOffset(300, 30),
	BackgroundTransparency = 1,
	Font = Ui.Font,
	TextScaled = true,
	TextColor3 = Theme.White,
	Text = "",
	Visible = false,
	Parent = gui,
}, { Ui.textStroke(2.5) })

-- Charging and throwing ---------------------------------------------------------------------

local charging = false
local chargeStart = 0
local lastSent = 0

-- The needle swings 0 -> 1 -> 0 -> 1 ... while you hold.
local function meterValue(): number
	local t = (os.clock() - chargeStart) * Config.MeterSpeed * 2
	local p = 1 - math.abs((t % 2) - 1)
	-- Eased so the needle speeds up as it nears the PERFECT end.
	return p ^ Config.MeterEase
end

local function startCharge()
	if busy and os.clock() - busySince > Config.FlightTimeout + Config.MaxRollTime + 3 then
		busy = false -- safety: never stay stuck if a result got lost
	end
	if busy then
		-- Clicking while the throw is still going snaps the camera back.
		if Effects.isFollowing() then
			Effects.stopFollow(0)
		end
		return
	end
	if charging or shop.Visible or PetUi.isBlocking() or anyPanelOpen() or os.clock() - lastSent < Config.ThrowCooldown then
		return
	end
	charging = true
	chargeStart = os.clock() -- the needle starts at the bottom
	meter.Visible = true
	Ui.pop(meter, 0.15)
end

local function release()
	if not charging then
		return
	end
	charging = false
	meter.Visible = false
	lastSent = os.clock()
	-- Turn to face down the field so the throw looks right (it always goes straight).
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local p = root.Position
		root.CFrame = CFrame.lookAt(p, p + Vector3.new(0, 0, -1))
	end
	busy = true
	busySince = os.clock()
	requestRemote:FireServer("Throw", meterValue())
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or isTouch then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		startCharge()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		release()
	end
end)
throwButton.MouseButton1Down:Connect(startCharge)
throwButton.MouseButton1Up:Connect(release)
throwButton.MouseLeave:Connect(release)

RunService.RenderStepped:Connect(function()
	if charging then
		local v = meterValue()
		needle.Position = UDim2.fromScale(v, 0.5)
		needle.BackgroundColor3 = if v >= Config.PerfectThreshold then Theme.Yellow else Theme.White
	elseif hint.Visible then
		hint.Rotation = math.sin(os.clock() * 3) * 2
	end
	status.Visible = busy and not hint.Visible
	status.Text = if Effects.isFollowing()
		then (if isTouch then "Tap THROW to skip" else "Click to skip")
		else "Wait for it..."
	throwButton.Text = if busy then "..." else "THROW!"
end)

-- Auto Throw (game pass): charges and lets go by itself, aiming for a random
-- spot in the upper part of the meter.
task.spawn(function()
	while true do
		task.wait(0.25)
		if autoOn and state.AutoThrow and not busy and not charging and not shop.Visible and not PetUi.isBlocking() and os.clock() - lastResult > 1.2 then
			startCharge()
			if charging then
				local target = Config.AutoThrowMin + math.random() * (Config.AutoThrowMax - Config.AutoThrowMin)
				task.wait(target / (Config.MeterSpeed * 2))
				release()
			end
		end
	end
end)

-- First-time tips -------------------------------------------------------------------
-- A bouncing arrow points new players at the next thing to do. Each tip shows
-- only while it's useful and they all stop after the first rebirth.

local tipArrow = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Size = UDim2.fromOffset(50, 60),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 15,
	Parent = gui,
})
-- A clean down-arrow: a dark outline shape with a yellow one on top. The
-- triangle head is a turned square cut in half by a CanvasGroup.
local function arrowPart(color: Color3, z: number, stemWidth: number, stemTop: number, stemBottom: number, headWidth: number, headTop: number)
	make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, stemTop),
		Size = UDim2.fromOffset(stemWidth, stemBottom - stemTop),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = z,
		Parent = tipArrow,
	})
	local head = make("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, headTop),
		Size = UDim2.fromOffset(headWidth, headWidth / 2),
		BackgroundTransparency = 1,
		ZIndex = z,
		Parent = tipArrow,
	})
	make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(headWidth / math.sqrt(2), headWidth / math.sqrt(2)),
		Rotation = 45,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = z,
		Parent = head,
	})
end
arrowPart(Color3.fromRGB(30, 30, 40), 15, 22, 0, 37, 50, 35) -- outline
arrowPart(Theme.Yellow, 16, 14, 4, 41, 30, 39) -- fill
local tipText = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 1),
	Size = UDim2.fromOffset(300, 34),
	BackgroundTransparency = 1,
	Font = Ui.Font,
	TextScaled = true,
	TextColor3 = Theme.Yellow,
	Text = "",
	Visible = false,
	ZIndex = 15,
	Parent = gui,
}, { Ui.textStroke(3) })

local function currentTip(): (GuiObject?, string)
	if state.Rebirths > 0 or busy or charging or anyPanelOpen() or shop.Visible or PetUi.isBlocking() then
		return nil, ""
	end
	local ownsOnlyPebble = next(state.Owned) == "Pebble" and next(state.Owned, "Pebble") == nil
	if state.TotalThrows >= 1 and state.StrengthLevel == 1 and state.Coins >= Config.StrengthCost(1) then
		return upgradeButton, "Buy STRENGTH to throw farther!"
	elseif state.StrengthLevel >= 2 and ownsOnlyPebble and state.Coins >= Config.Throwables[2].Price then
		return shopButton, "New throwable = more coins!"
	elseif #state.Pets == 0 and state.Coins >= Pets.Eggs[1].Price then
		return eggsButton, "Hatch a pet to boost coins!"
	end
	return nil, ""
end

RunService.RenderStepped:Connect(function()
	local target, text = currentTip()
	tipArrow.Visible = target ~= nil
	tipText.Visible = target ~= nil
	if target then
		local pos = target.AbsolutePosition
		local size = target.AbsoluteSize
		local bob = math.abs(math.sin(os.clock() * 5)) * 10
		local x = math.clamp(pos.X + size.X / 2, 160, gui.AbsoluteSize.X - 160)
		tipArrow.Position = UDim2.fromOffset(pos.X + size.X / 2, pos.Y - 4 - bob)
		tipText.Position = UDim2.fromOffset(x, pos.Y - 66 - bob)
		tipText.Text = text
	end
end)

refresh()
requestRemote:FireServer("Ready")

-- Ask for fresh numbers now and then so the daily gift timer stays current.
task.spawn(function()
	while true do
		task.wait(120)
		requestRemote:FireServer("Ready")
	end
end)
