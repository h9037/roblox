--!strict
-- Client entry point: the on-screen UI and the hold-to-charge throw.
-- Hold the mouse button (or touch the screen) to charge, release to throw.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local requestRemote = remotes:WaitForChild("Request") :: RemoteEvent
local stateRemote = remotes:WaitForChild("State") :: RemoteEvent
local thrownRemote = remotes:WaitForChild("Thrown") :: RemoteEvent

local player = Players.LocalPlayer

local state = {
	Coins = 0,
	StrengthLevel = 1,
	Owned = { Pebble = true } :: { [string]: boolean },
	Equipped = "Pebble",
	BestThrow = 0,
	DoubleCoins = false,
}

-- Small UI helpers --------------------------------------------------------------

local function make(className: string, props: { [string]: any }, children: { Instance }?): any
	local obj = Instance.new(className)
	for k, v in props do
		if k ~= "Parent" then
			(obj :: any)[k] = v
		end
	end
	for _, child in children or {} do
		child.Parent = obj
	end
	if props.Parent then
		obj.Parent = props.Parent
	end
	return obj
end

local function corner(r: number): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0, r) })
end

local function short(n: number): string
	n = math.floor(n)
	local units = { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }
	for _, u in units do
		if n >= u[1] then
			return (("%.1f%s"):format(n / u[1], u[2]):gsub("%.0", ""))
		end
	end
	return tostring(n)
end

-- Build the screen --------------------------------------------------------------

local gui = make("ScreenGui", {
	Name = "GameUI",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	Parent = player:WaitForChild("PlayerGui"),
})

local coinLabel = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 12),
	Size = UDim2.fromOffset(260, 52),
	BackgroundColor3 = Color3.fromRGB(25, 30, 40),
	BackgroundTransparency = 0.15,
	TextColor3 = Color3.fromRGB(255, 215, 70),
	Font = Enum.Font.GothamBlack,
	TextScaled = true,
	Text = "0 coins",
	Parent = gui,
}, { corner(12), make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }) })

local hint = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -64),
	Size = UDim2.fromOffset(360, 26),
	BackgroundTransparency = 1,
	TextColor3 = Color3.new(1, 1, 1),
	TextStrokeTransparency = 0.4,
	Font = Enum.Font.GothamBold,
	TextScaled = true,
	Text = "Hold to charge, release to throw!",
	Parent = gui,
})

local powerBack = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -28),
	Size = UDim2.fromOffset(320, 26),
	BackgroundColor3 = Color3.fromRGB(25, 30, 40),
	BackgroundTransparency = 0.2,
	Visible = false,
	Parent = gui,
}, { corner(8) })
local powerFill = make("Frame", {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = Color3.fromRGB(80, 220, 120),
	Parent = powerBack,
}, { corner(8) })

local side = make("Frame", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(210, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	Parent = gui,
}, { make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })

local function button(text: string, color: Color3, order: number): TextButton
	return make("TextButton", {
		Size = UDim2.new(1, 0, 0, 52),
		BackgroundColor3 = color,
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		Text = text,
		LayoutOrder = order,
		AutoButtonColor = true,
		Parent = side,
	}, { corner(10), make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }) })
end

local strengthButton = button("Strength", Color3.fromRGB(230, 110, 40), 1)
local shopButton = button("Throwables", Color3.fromRGB(60, 120, 220), 2)
local passButton = button("2x Coins", Color3.fromRGB(150, 70, 210), 3)
passButton.Visible = Config.GamePasses.DoubleCoins ~= 0

local shop = make("ScrollingFrame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(0, 340, 0.6, 0),
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 6,
	BackgroundColor3 = Color3.fromRGB(25, 30, 40),
	BackgroundTransparency = 0.05,
	Visible = false,
	Parent = gui,
}, {
	corner(12),
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	make("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
})

local shopRows: { [string]: TextButton } = {}
for i, item in Config.Throwables do
	local row = make("TextButton", {
		Size = UDim2.new(1, 0, 0, 48),
		BackgroundColor3 = Color3.fromRGB(45, 52, 66),
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = i,
		Parent = shop,
	}, { corner(8), make("UIPadding", { PaddingLeft = UDim.new(0, 12) }) })
	row.Activated:Connect(function()
		requestRemote:FireServer("BuyOrEquip", item.Id)
	end)
	shopRows[item.Id] = row
end

-- Keep the UI in sync with the server's numbers -------------------------------------

local function refresh()
	coinLabel.Text = short(state.Coins) .. " coins"
	local level = state.StrengthLevel
	if level >= Config.Strength.MaxLevel then
		strengthButton.Text = ("Strength %d (max)"):format(level)
	else
		strengthButton.Text = ("Strength %d → %d\n%s coins"):format(level, level + 1, short(Config.StrengthCost(level)))
	end
	strengthButton.AutoButtonColor = state.Coins >= Config.StrengthCost(level)
	strengthButton.BackgroundTransparency = if state.Coins >= Config.StrengthCost(level) then 0 else 0.4
	passButton.Text = if state.DoubleCoins then "2x Coins: owned" else "2x Coins"

	for _, item in Config.Throwables do
		local row = shopRows[item.Id]
		local label
		if state.Equipped == item.Id then
			label = "✔ " .. item.Name .. "  (equipped)"
		elseif state.Owned[item.Id] then
			label = item.Name .. "  ×" .. item.Multiplier .. "  - equip"
		else
			label = item.Name .. "  ×" .. item.Multiplier .. "  - " .. short(item.Price) .. " coins"
		end
		row.Text = label
		row.BackgroundColor3 = if state.Equipped == item.Id
			then Color3.fromRGB(40, 140, 80)
			elseif state.Owned[item.Id] or state.Coins >= item.Price then Color3.fromRGB(45, 52, 66)
			else Color3.fromRGB(35, 38, 46)
	end
end

stateRemote.OnClientEvent:Connect(function(newState)
	for k, v in newState do
		(state :: any)[k] = v
	end
	refresh()
end)

strengthButton.Activated:Connect(function()
	requestRemote:FireServer("BuyStrength")
end)
shopButton.Activated:Connect(function()
	shop.Visible = not shop.Visible
end)
passButton.Activated:Connect(function()
	if Config.GamePasses.DoubleCoins ~= 0 and not state.DoubleCoins then
		MarketplaceService:PromptGamePassPurchase(player, Config.GamePasses.DoubleCoins)
	end
end)

-- Floating "+coins" text where the throw landed -----------------------------------------

thrownRemote.OnClientEvent:Connect(function(result)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Position = result.Position + Vector3.new(0, 4, 0)
	anchor.Parent = workspace

	local board = make("BillboardGui", {
		Size = UDim2.fromOffset(240, 80),
		AlwaysOnTop = true,
		Parent = anchor,
	})
	make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(255, 215, 70),
		TextStrokeTransparency = 0.2,
		Text = ("+%s\n%d studs"):format(short(result.Coins), math.floor(result.Distance)),
		Parent = board,
	})
	TweenService:Create(anchor, TweenInfo.new(1.5), { Position = anchor.Position + Vector3.new(0, 8, 0) }):Play()
	task.delay(1.6, function()
		anchor:Destroy()
	end)
	hint.Visible = false
end)

-- Hold to charge, release to throw ------------------------------------------------------

local charging = false
local chargeStart = 0
local lastSent = 0

local function isThrowInput(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not isThrowInput(input) or shop.Visible then
		return
	end
	charging = true
	chargeStart = os.clock()
	powerBack.Visible = true
end)

UserInputService.InputEnded:Connect(function(input)
	if not charging or not isThrowInput(input) then
		return
	end
	charging = false
	powerBack.Visible = false
	local charge = math.clamp((os.clock() - chargeStart) / Config.MaxChargeTime, 0, 1)
	if os.clock() - lastSent >= Config.ThrowCooldown then
		lastSent = os.clock()
		requestRemote:FireServer("Throw", charge)
	end
end)

RunService.RenderStepped:Connect(function()
	if charging then
		local charge = math.clamp((os.clock() - chargeStart) / Config.MaxChargeTime, 0, 1)
		powerFill.Size = UDim2.fromScale(charge, 1)
		powerFill.BackgroundColor3 = Color3.fromRGB(80, 220, 120):Lerp(Color3.fromRGB(240, 70, 60), charge)
	end
end)

refresh()
requestRemote:FireServer("Ready")
