--!strict
-- Egg shop, hatching animation and the pet inventory.
-- Main.client sets this up with PetUi.init(...) and calls PetUi.refresh()
-- whenever new numbers arrive from the server.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Pets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pets"))
local Ui = require(script.Parent.Ui)
local Effects = require(script.Parent.Effects)
local Theme = Config.Theme
local make = Ui.make

local GREY = Color3.fromRGB(130, 140, 150)

export type Context = {
	Gui: ScreenGui,
	State: any, -- Main's state table (Coins, Pets, EquippedPets, PetSlots, PetBoost, ExtraPetSlots)
	Request: RemoteEvent,
	Hatched: RemoteEvent,
	Panel: (string, Color3, number) -> (Frame, Frame),
	OpenPanel: (GuiObject) -> (),
	ShowBanner: (string, Color3) -> (),
	Badge: TextLabel, -- the "!" badge to copy
	IsTouch: boolean,
}

local PetUi = {}

local ctx: Context
local state: any
local eggsPanel: Frame
local petsPanel: Frame
local overlay: Frame
local hatching = false

-- 3D previews ----------------------------------------------------------------------

local function viewport(parent: Instance, model: Model, distance: number, z: number): ViewportFrame
	local vf = make("ViewportFrame", {
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 200),
		LightDirection = Vector3.new(-1, -1, -1),
		ZIndex = z,
		Parent = parent,
	})
	model.Parent = vf
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.CFrame = CFrame.lookAt(Vector3.new(0, distance * 0.25, -distance), Vector3.zero)
	cam.Parent = vf
	vf.CurrentCamera = cam
	return vf
end

local spinning: { Model } = {}
RunService.RenderStepped:Connect(function()
	local cf = CFrame.Angles(0, os.clock() * 1.2, 0)
	for i = #spinning, 1, -1 do
		local m = spinning[i]
		if not m.Parent then
			table.remove(spinning, i)
		else
			local vf = m:FindFirstAncestorOfClass("ViewportFrame")
			local frame = vf and vf:FindFirstAncestorWhichIsA("GuiObject")
			if vf and vf.Visible and (not frame or frame.Visible) then
				Pets.Place(m, cf)
			end
		end
	end
end)

local function petViewport(parent: Instance, def: Pets.PetDef, z: number, spin: boolean): ViewportFrame
	local model = Pets.BuildModel(def)
	local vf = viewport(parent, model, def.Size * 3.2, z)
	Pets.Place(model, CFrame.Angles(0, math.pi * 0.15, 0))
	if spin then
		table.insert(spinning, model)
	end
	return vf
end

local function rarityColor(def: Pets.PetDef): Color3
	return Pets.Rarities[def.Rarity].Color
end

local function pct(boost: number): string
	return "+" .. math.floor(boost * 100 + 0.5) .. "%"
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local base: { [string]: any } = {
		BackgroundTransparency = 1,
		Font = Ui.Font,
		TextScaled = true,
		TextColor3 = Theme.White,
		Parent = parent,
	}
	for k, v in props do
		base[k] = v
	end
	return make("TextLabel", base, { Ui.textStroke(2) })
end

-- Egg shop ---------------------------------------------------------------------------

local eggIndex = 1
local eggView: Frame
local eggName: TextLabel
local oddsList: Frame
local hatchButton: TextButton

local function showEgg(i: number)
	eggIndex = ((i - 1) % #Pets.Eggs) + 1
	local egg = Pets.Eggs[eggIndex]
	for _, c in eggView:GetChildren() do
		if c:IsA("ViewportFrame") then
			c:Destroy()
		end
	end
	local model = Pets.BuildEgg(egg)
	local vf = viewport(eggView, model, 9, 11)
	vf.Size = UDim2.fromScale(1, 1)
	table.insert(spinning, model)
	eggName.Text = egg.Name

	for _, c in oddsList:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	for order, odd in egg.Odds do
		local def = Pets.Get(odd.Pet)
		if def then
			local row = make("Frame", {
				Size = UDim2.new(1, 0, 0, 48),
				BackgroundColor3 = Theme.White,
				LayoutOrder = order,
				ZIndex = 10,
				Parent = oddsList,
			}, { Ui.corner(10), Ui.stroke(2.5), Ui.gradient(rarityColor(def)) })
			local pv = petViewport(row, def, 11, false)
			pv.Size = UDim2.fromOffset(46, 46)
			label(row, { Position = UDim2.fromOffset(48, 4), Size = UDim2.new(0.55, -48, 0, 22), Text = def.Name, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 11 })
			label(row, { Position = UDim2.fromOffset(48, 26), Size = UDim2.new(0.55, -48, 0, 18), Text = pct(def.Boost) .. " coins", TextColor3 = Theme.Yellow, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 11 })
			label(row, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.new(0.4, 0, 0, 30), Text = odd.Chance .. "%", TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 11 })
		end
	end
	PetUi.refresh()
end

local function buildEggShop()
	local body
	eggsPanel, body = ctx.Panel("EGGS", Color3.fromRGB(230, 150, 40), 470)
	-- Left: the egg, its name and arrows. Right: what can hatch from it.
	local left = make("Frame", { Size = UDim2.new(0.42, 0, 1, -80), BackgroundTransparency = 1, ZIndex = 10, Parent = body })
	eggView = make("Frame", { Size = UDim2.new(1, 0, 1, -40), BackgroundTransparency = 1, ZIndex = 10, Parent = left })
	eggName = label(left, { Position = UDim2.new(0, 34, 1, -36), Size = UDim2.new(1, -68, 0, 32), Text = "", ZIndex = 11 })
	local prev = Ui.button({ Text = "<", Color = Theme.Blue, Size = UDim2.fromOffset(34, 34), Parent = left })
	prev.Position = UDim2.new(0, 0, 1, -36)
	prev.ZIndex = 11
	local nxt = Ui.button({ Text = ">", Color = Theme.Blue, Size = UDim2.fromOffset(34, 34), Parent = left })
	nxt.Position = UDim2.new(1, -34, 1, -36)
	nxt.ZIndex = 11
	prev.Activated:Connect(function()
		Effects.sound("Click")
		showEgg(eggIndex - 1)
	end)
	nxt.Activated:Connect(function()
		Effects.sound("Click")
		showEgg(eggIndex + 1)
	end)

	oddsList = make("Frame", {
		Position = UDim2.new(0.45, 0, 0, 0),
		Size = UDim2.new(0.55, 0, 1, -80),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = body,
	}, { make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })

	hatchButton = Ui.button({ Text = "HATCH", Color = Theme.Green, Size = UDim2.new(1, 0, 0, 70), Parent = body })
	hatchButton.Position = UDim2.new(0, 0, 1, -70)
	hatchButton.ZIndex = 10
	hatchButton.Activated:Connect(function()
		local egg = Pets.Eggs[eggIndex]
		if hatching then
			return
		end
		if #state.Pets >= Pets.MaxStorage then
			Effects.sound("Error")
			Ui.shake(hatchButton)
			ctx.ShowBanner("PET STORAGE FULL!", Theme.Pink)
		elseif state.Coins >= egg.Price then
			Effects.sound("Click")
			ctx.Request:FireServer("Hatch", egg.Id)
		else
			Effects.sound("Error")
			Ui.shake(hatchButton)
		end
	end)
end

-- Hatching animation -----------------------------------------------------------------

local function buildOverlay()
	overlay = make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		Visible = false,
		ZIndex = 20,
		Active = true,
		Parent = ctx.Gui,
	})
end

local function playHatch(result: { Egg: string, Pet: string, Uid: number, Equipped: boolean })
	local egg = Pets.GetEgg(result.Egg)
	local def = Pets.Get(result.Pet)
	if not egg or not def then
		return
	end
	hatching = true
	eggsPanel.Visible = false
	for _, c in overlay:GetChildren() do
		c:Destroy()
	end
	overlay.Visible = true
	overlay.BackgroundTransparency = 1
	Ui.tween(overlay, 0.25, { BackgroundTransparency = 0.35 })

	local holder = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(340, 340),
		BackgroundTransparency = 1,
		ZIndex = 21,
		Parent = overlay,
	})
	local eggModel = Pets.BuildEgg(egg)
	local vf = viewport(holder, eggModel, 9, 22)
	vf.Size = UDim2.fromScale(1, 1)

	-- Wobble harder and faster, then crack.
	local start = os.clock()
	local wobbleTime = 1.8
	while os.clock() - start < wobbleTime do
		local k = (os.clock() - start) / wobbleTime
		local wobble = math.sin(os.clock() * (10 + k * 30)) * (0.1 + k * 0.35)
		Pets.Place(eggModel, CFrame.Angles(0, 0, wobble))
		if math.random() < 0.08 + k * 0.1 then
			Effects.sound("Click", 0.8 + k)
		end
		task.wait()
	end

	-- Flash, then the pet.
	local flash = make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 30,
		Parent = overlay,
	})
	Ui.tween(flash, 0.6, { BackgroundTransparency = 1 })
	eggModel:Destroy()
	vf:Destroy()
	local big = def.Rarity == "Legendary" or def.Rarity == "Epic"
	Effects.sound("Hatch", if big then 1.6 else 1.2)
	Effects.shake(if big then 2 else 1)
	local petVf = petViewport(holder, def, 22, true)
	petVf.Size = UDim2.fromScale(1, 1)
	Ui.scaleOf(holder).Scale = 0.3
	Ui.tween(Ui.scaleOf(holder), 0.5, { Scale = 1 }, Enum.EasingStyle.Back)

	-- Rays behind the pet in its rarity color.
	local rays = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(560, 560),
		BackgroundTransparency = 1,
		ZIndex = 20,
		Parent = overlay,
	})
	for r = 0, 5 do
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0, 60, 1, 0),
			Rotation = r * 30,
			BackgroundColor3 = rarityColor(def),
			BorderSizePixel = 0,
			ZIndex = 20,
			Parent = rays,
		}, {
			make("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5, 0.2),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})
	end
	task.spawn(function()
		while rays.Parent do
			rays.Rotation += 1
			task.wait()
		end
	end)

	local name = label(overlay, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.45, 170),
		Size = UDim2.fromOffset(460, 60),
		Text = def.Name .. "!",
		ZIndex = 23,
	})
	label(overlay, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.45, 230),
		Size = UDim2.fromOffset(400, 36),
		Text = string.upper(def.Rarity) .. "   " .. pct(def.Boost) .. " coins",
		TextColor3 = rarityColor(def),
		ZIndex = 23,
	})
	label(overlay, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.45, 272),
		Size = UDim2.fromOffset(400, 28),
		Text = if result.Equipped then "Equipped! It follows you now." else "Open PETS to equip it",
		ZIndex = 23,
	})
	Ui.pop(name, 0.4)

	-- Close on click/tap or after a few seconds.
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		Ui.tween(overlay, 0.2, { BackgroundTransparency = 1 })
		task.wait(0.2)
		overlay.Visible = false
		ctx.Request:FireServer("HatchSeen", result.Uid) -- now the pet can come out
		for _, c in overlay:GetChildren() do
			c:Destroy()
		end
		hatching = false
		ctx.OpenPanel(eggsPanel) -- back to the egg shop for another go
	end
	local button = make("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 40,
		Parent = overlay,
	})
	task.delay(0.6, function()
		button.Activated:Connect(close)
	end)
	task.delay(3.5, close)
end

-- Pet inventory ----------------------------------------------------------------------

local petGrid: ScrollingFrame
local petsTitle: TextLabel
local petsInfo: TextLabel
local selectedUid: number? = nil
local selectedName: TextLabel
local equipButton: TextButton
local deleteButton: TextButton
local slotsButton: TextButton
local deleteArmed = false
local lastGridKey = ""

local function isEquipped(uid: number): boolean
	return table.find(state.EquippedPets, uid) ~= nil
end

local function petDefOf(uid: number): Pets.PetDef?
	for _, pet in state.Pets do
		if pet.Uid == uid then
			return Pets.Get(pet.Id)
		end
	end
	return nil
end

local function refreshSelection()
	local def = if selectedUid then petDefOf(selectedUid) else nil
	if not def or not selectedUid then
		selectedUid = nil
		selectedName.Text = "Tap a pet"
		selectedName.TextColor3 = Theme.White
		equipButton.Visible = false
		deleteButton.Visible = false
		return
	end
	selectedName.Text = def.Name .. "  " .. pct(def.Boost)
	selectedName.TextColor3 = rarityColor(def)
	equipButton.Visible = true
	deleteButton.Visible = true
	local on = isEquipped(selectedUid)
	equipButton.Text = if on then "UNEQUIP" else "EQUIP"
	Ui.setButtonColor(equipButton, if on then Theme.Orange elseif #state.EquippedPets < state.PetSlots then Theme.Green else GREY)
	deleteButton.Text = if deleteArmed then "SURE?" else "DELETE"
	Ui.setButtonColor(deleteButton, if deleteArmed then Theme.Pink else Color3.fromRGB(200, 70, 70))
end

local function rebuildGrid()
	for _, c in petGrid:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	-- Equipped first, then strongest first.
	local sorted = table.clone(state.Pets)
	table.sort(sorted, function(a, b)
		local ea, eb = isEquipped(a.Uid), isEquipped(b.Uid)
		if ea ~= eb then
			return ea
		end
		local da, db = Pets.Get(a.Id), Pets.Get(b.Id)
		local ba, bb = if da then da.Boost else 0, if db then db.Boost else 0
		if ba ~= bb then
			return ba > bb
		end
		return a.Uid < b.Uid
	end)
	for order, pet in sorted do
		local def = Pets.Get(pet.Id)
		if not def then
			continue
		end
		local card = make("TextButton", {
			BackgroundColor3 = Theme.White,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = order,
			ZIndex = 10,
			Parent = petGrid,
		}, { Ui.corner(12), Ui.stroke(if pet.Uid == selectedUid then 5 else 3, if pet.Uid == selectedUid then Theme.Yellow else nil), Ui.gradient(rarityColor(def)) })
		local pv = petViewport(card, def, 11, false)
		pv.Position = UDim2.fromOffset(6, 2)
		pv.Size = UDim2.new(1, -12, 1, -26)
		label(card, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.new(1, -8, 0, 20), Text = pct(def.Boost), TextColor3 = Theme.Yellow, ZIndex = 12 })
		if isEquipped(pet.Uid) then
			label(card, {
				Position = UDim2.fromOffset(4, 2),
				Size = UDim2.fromOffset(24, 24),
				Text = "E",
				BackgroundTransparency = 0,
				BackgroundColor3 = Theme.Green,
				ZIndex = 12,
			})
		end
		card.Activated:Connect(function()
			Effects.sound("Click")
			if selectedUid == pet.Uid and not PetUi.IsTouch then
				-- Click a selected pet again to equip/unequip it quickly.
				ctx.Request:FireServer(if isEquipped(pet.Uid) then "UnequipPet" else "EquipPet", pet.Uid)
			end
			selectedUid = pet.Uid
			deleteArmed = false
			lastGridKey = "" -- redraw the highlight
			PetUi.refresh()
		end)
	end
end

local function buildInventory()
	local body
	petsPanel, body = ctx.Panel("PETS", Color3.fromRGB(150, 80, 220), 520)
	petsTitle = petsPanel:FindFirstChildOfClass("TextLabel") :: TextLabel
	petsInfo = label(body, { Size = UDim2.new(1, 0, 0, 26), Text = "", ZIndex = 10 })
	petGrid = make("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 32),
		Size = UDim2.new(1, 0, 1, -32 - 130),
		BackgroundTransparency = 1,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 8,
		ZIndex = 10,
		Parent = body,
	}, {
		make("UIGridLayout", { CellSize = UDim2.fromOffset(98, 108), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		Ui.padding(4),
	})

	-- Selected pet bar
	selectedName = label(body, { Position = UDim2.new(0, 0, 1, -124), Size = UDim2.new(0.44, 0, 0, 50), Text = "Tap a pet", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 10 })
	equipButton = Ui.button({ Text = "EQUIP", Color = Theme.Green, Size = UDim2.new(0.27, -4, 0, 50), Parent = body })
	equipButton.Position = UDim2.new(0.46, 0, 1, -124)
	equipButton.ZIndex = 10
	deleteButton = Ui.button({ Text = "DELETE", Color = Color3.fromRGB(200, 70, 70), Size = UDim2.new(0.27, -4, 0, 50), Parent = body })
	deleteButton.Position = UDim2.new(0.73, 4, 1, -124)
	deleteButton.ZIndex = 10

	local equipBest = Ui.button({ Text = "EQUIP BEST", Color = Theme.Yellow, Size = UDim2.new(0.6, -6, 0, 62), Parent = body })
	equipBest.Position = UDim2.new(0, 0, 1, -62)
	equipBest.ZIndex = 10
	slotsButton = Ui.button({ Text = "+2 SLOTS", Color = Theme.Purple, Size = UDim2.new(0.4, 0, 0, 62), Parent = body })
	slotsButton.Position = UDim2.new(0.6, 6, 1, -62)
	slotsButton.ZIndex = 10

	equipButton.Activated:Connect(function()
		if not selectedUid then
			return
		end
		if isEquipped(selectedUid) then
			ctx.Request:FireServer("UnequipPet", selectedUid)
		elseif #state.EquippedPets < state.PetSlots then
			ctx.Request:FireServer("EquipPet", selectedUid)
		else
			Effects.sound("Error")
			Ui.shake(equipButton)
			ctx.ShowBanner("ALL SLOTS FULL!", Theme.Pink)
			return
		end
		Effects.sound("Click")
	end)
	deleteButton.Activated:Connect(function()
		if not selectedUid then
			return
		end
		if deleteArmed then
			Effects.sound("Click")
			ctx.Request:FireServer("DeletePet", selectedUid)
			selectedUid = nil
			deleteArmed = false
		else
			deleteArmed = true
			Effects.sound("Error")
			Ui.shake(deleteButton)
			task.delay(2.5, function()
				deleteArmed = false
				PetUi.refresh()
			end)
		end
		PetUi.refresh()
	end)
	equipBest.Activated:Connect(function()
		Effects.sound("Click")
		ctx.Request:FireServer("EquipBest")
	end)
	slotsButton.Activated:Connect(function()
		Effects.sound("Click")
		if Config.GamePasses.ExtraPetSlots ~= 0 and not state.ExtraPetSlots then
			MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, Config.GamePasses.ExtraPetSlots)
		end
	end)
end

-- Public -----------------------------------------------------------------------------

PetUi.IsTouch = false
local petsBadge: TextLabel

function PetUi.init(context: Context, eggsButton: TextButton, petsButton: TextButton)
	ctx = context
	state = context.State
	PetUi.IsTouch = context.IsTouch
	buildEggShop()
	buildInventory()
	buildOverlay()
	petsBadge = context.Badge:Clone()
	petsBadge.Visible = false
	petsBadge.Parent = petsButton
	showEgg(1)

	eggsButton.Activated:Connect(function()
		Effects.sound("Click")
		if eggsPanel.Visible then
			eggsPanel.Visible = false
		else
			ctx.OpenPanel(eggsPanel)
		end
	end)
	petsButton.Activated:Connect(function()
		Effects.sound("Click")
		if petsPanel.Visible then
			petsPanel.Visible = false
			return
		end
		lastGridKey = ""
		ctx.OpenPanel(petsPanel)
		PetUi.refresh()
	end)

	-- The egg stands in the pen open the shop on their egg.
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local eggId = prompt:GetAttribute("EggId")
		if type(eggId) ~= "string" then
			return
		end
		for i, egg in Pets.Eggs do
			if egg.Id == eggId then
				Effects.sound("Click")
				showEgg(i)
				ctx.OpenPanel(eggsPanel)
			end
		end
	end)

	ctx.Hatched.OnClientEvent:Connect(function(result)
		task.spawn(playHatch, result)
	end)

	task.spawn(function()
		while true do
			if petsBadge.Visible then
				Ui.pop(petsBadge, 0.3)
			end
			task.wait(0.9)
		end
	end)
end

-- True while a pet window or the hatch animation is up (no throwing then).
function PetUi.isBlocking(): boolean
	return hatching or eggsPanel.Visible or petsPanel.Visible
end

function PetUi.refresh()
	if not ctx then
		return
	end
	local egg = Pets.Eggs[eggIndex]
	hatchButton.Text = "HATCH  $" .. Ui.short(egg.Price)
	Ui.setButtonColor(hatchButton, if state.Coins >= egg.Price then Theme.Green else GREY)

	petsTitle.Text = ("PETS  %d/%d"):format(#state.Pets, Pets.MaxStorage)
	petsInfo.Text = ("Equipped %d/%d   %s coins"):format(#state.EquippedPets, state.PetSlots, pct(state.PetBoost))
	local showSlots = Config.GamePasses.ExtraPetSlots ~= 0
	slotsButton.Visible = showSlots
	slotsButton.Text = if state.ExtraPetSlots then "+2 OWNED" else "+2 SLOTS"

	-- "!" on the PETS button when Equip Best would do better than now.
	local boosts = {}
	for _, pet in state.Pets do
		local def = Pets.Get(pet.Id)
		table.insert(boosts, if def then def.Boost else 0)
	end
	table.sort(boosts, function(a, b)
		return a > b
	end)
	local best = 0
	for i = 1, math.min(state.PetSlots, #boosts) do
		best += boosts[i]
	end
	petsBadge.Visible = best > state.PetBoost + 0.001

	local parts = {}
	for _, pet in state.Pets do
		table.insert(parts, pet.Uid .. (if isEquipped(pet.Uid) then "e" else ""))
	end
	local key = table.concat(parts, ",")
	if petsPanel.Visible and key ~= lastGridKey then
		lastGridKey = key
		rebuildGrid()
	elseif not petsPanel.Visible then
		lastGridKey = ""
	end
	refreshSelection()
end

return PetUi
