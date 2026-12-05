--!strict
-- "Juice": sounds, screen shake, particle bursts, floating numbers and the
-- camera that chases your throw. None of this changes gameplay; it just
-- makes every action feel loud and rewarding.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Ui = require(script.Parent.Ui)
local Theme = Config.Theme

local Effects = {}

-- Sounds ---------------------------------------------------------------------

local soundCache: { [string]: Sound } = {}

Effects.soundsOn = true -- the SFX button in the corner switches this

local function makeSound(name: string, id: string): Sound
	local s = Instance.new("Sound")
	s.Name = "Sfx_" .. name
	s.SoundId = id
	s.Volume = (Config.SoundVolumes :: any)[name] or 0.6
	s.Parent = SoundService
	soundCache[name] = s
	return s
end

-- Load every sound up front, so the first play isn't silent while it loads,
-- and say in the Output window if one can't be loaded.
task.spawn(function()
	local list = {}
	for name, id in Config.Sounds :: any do
		if id ~= "" then
			table.insert(list, makeSound(name, id))
		end
	end
	game:GetService("ContentProvider"):PreloadAsync(list, function(assetId, status)
		if status ~= Enum.AssetFetchStatus.Success then
			warn(("[Sounds] Could not load %s (%s). It may be private or not allowed in this game."):format(assetId, tostring(status)))
		end
	end)
end)

function Effects.sound(name: string, pitch: number?, volume: number?)
	local id = (Config.Sounds :: any)[name] :: string?
	if not id or id == "" or not Effects.soundsOn then
		return
	end
	local s = soundCache[name] or makeSound(name, id)
	s.PlaybackSpeed = pitch or 1
	s.Volume = volume or (Config.SoundVolumes :: any)[name] or 0.6
	s.TimePosition = 0
	s:Play()
end

-- Camera: shake and follow ----------------------------------------------------------

local shakeAmount = 0
local followTarget: BasePart? = nil
local followUntil = 0
local followCF: CFrame? = nil

function Effects.shake(amount: number)
	shakeAmount = math.max(shakeAmount, amount)
end

function Effects.follow(part: BasePart)
	followTarget = part
	followCF = nil
	followUntil = os.clock() + Config.FlightTimeout + Config.MaxRollTime
end

function Effects.isFollowing(): boolean
	return followTarget ~= nil
end

function Effects.stopFollow(delaySeconds: number)
	followUntil = math.min(followUntil, os.clock() + delaySeconds)
end

RunService:BindToRenderStep("ThrowCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local target = followTarget
	if target and target.Parent and os.clock() < followUntil then
		-- Take over the camera completely while the throw is in the air.
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Scriptable
		end
		-- Chase cam: sit above and behind the throw, looking at it.
		-- Only the camera's angle is smoothed; its position stays locked to
		-- the throw, so even very fast throws never leave the camera behind.
		local pos = target.Position
		local goalOffset = Vector3.new(28, 16, 40)
		local offset = if followCF then followCF.Position else camera.CFrame.Position - pos
		offset = offset:Lerp(goalOffset, math.clamp(dt * 4, 0, 1))
		followCF = CFrame.new(offset)
		camera.CFrame = CFrame.lookAt(pos + offset, pos)
	elseif target then
		-- Hand the camera back to the player.
		followTarget = nil
		followCF = nil
		camera.CameraType = Enum.CameraType.Custom
	end
	if shakeAmount > 0.01 then
		local r = shakeAmount
		camera.CFrame *= CFrame.Angles(math.rad(math.random(-100, 100) / 100 * r), math.rad(math.random(-100, 100) / 100 * r), 0)
		shakeAmount *= math.exp(-dt * 10)
	end
end)

-- World effects ------------------------------------------------------------------

local function anchorAt(position: Vector3, lifetime: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.Position = position
	p.Parent = Workspace
	task.delay(lifetime, function()
		p:Destroy()
	end)
	return p
end

-- A burst of stars and dust where the throw lands.
function Effects.burst(position: Vector3, big: boolean)
	local p = anchorAt(position + Vector3.new(0, 1, 0), 3)
	local stars = Instance.new("ParticleEmitter")
	stars.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	stars.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.Yellow),
		ColorSequenceKeypoint.new(0.5, Theme.Pink),
		ColorSequenceKeypoint.new(1, Theme.Blue),
	})
	stars.Size = NumberSequence.new(if big then 3 else 1.8, 0)
	stars.Lifetime = NumberRange.new(0.6, 1.2)
	stars.Speed = NumberRange.new(if big then 50 else 30, if big then 90 else 50)
	stars.SpreadAngle = Vector2.new(70, 70)
	stars.Acceleration = Vector3.new(0, -60, 0)
	stars.LightEmission = 0.7
	stars.Rate = 0
	stars.EmissionDirection = Enum.NormalId.Top
	stars.Parent = p
	stars:Emit(if big then 80 else 35)

	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(240, 230, 200))
	dust.Size = NumberSequence.new(3, 9)
	dust.Transparency = NumberSequence.new(0.3, 1)
	dust.Lifetime = NumberRange.new(0.6, 1)
	dust.Speed = NumberRange.new(10, 20)
	dust.SpreadAngle = Vector2.new(90, 10)
	dust.Rate = 0
	dust.Parent = p
	dust:Emit(14)
end

-- Big bouncing "+123" text floating over the landing spot.
function Effects.popup(position: Vector3, text: string, sub: string, color: Color3)
	local p = anchorAt(position + Vector3.new(0, 6, 0), 2.2)
	local board = Ui.make("BillboardGui", {
		Size = UDim2.fromOffset(320, 140),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Parent = p,
	})
	local main = Ui.make("TextLabel", {
		Size = UDim2.fromScale(1, 0.62),
		BackgroundTransparency = 1,
		Font = Ui.Font,
		TextScaled = true,
		TextColor3 = color,
		Text = text,
		Parent = board,
	}, { Ui.textStroke(4) })
	Ui.make("TextLabel", {
		Position = UDim2.fromScale(0, 0.62),
		Size = UDim2.fromScale(1, 0.38),
		BackgroundTransparency = 1,
		Font = Ui.Font,
		TextScaled = true,
		TextColor3 = Theme.White,
		Text = sub,
		Parent = board,
	}, { Ui.textStroke(3) })
	local scale = Ui.scaleOf(main)
	scale.Scale = 0.2
	Ui.tween(scale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
	Ui.tween(p, 2, { Position = p.Position + Vector3.new(0, 10, 0) })
	task.delay(1.5, function()
		for _, child in board:GetDescendants() do
			if child:IsA("TextLabel") then
				Ui.tween(child, 0.5, { TextTransparency = 1 })
			elseif child:IsA("UIStroke") then
				Ui.tween(child, 0.5, { Transparency = 1 })
			end
		end
	end)
end

-- Little coins that fly from the middle of the screen into the coin counter.
function Effects.coinRain(gui: ScreenGui, target: GuiObject, count: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local view = camera.ViewportSize
	local goal = target.AbsolutePosition + target.AbsoluteSize / 2
	for i = 1, count do
		local coin = Ui.make("TextLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(34, 34),
			Position = UDim2.fromOffset(view.X / 2 + math.random(-160, 160), view.Y / 2 + math.random(-90, 90)),
			BackgroundColor3 = Theme.Yellow,
			Text = "$",
			Font = Ui.Font,
			TextScaled = true,
			TextColor3 = Color3.fromRGB(160, 100, 0),
			ZIndex = 20,
			Parent = gui,
		}, { Ui.corner(17), Ui.stroke(2.5) })
		task.delay(i * 0.03, function()
			Ui.tween(coin, 0.55, { Position = UDim2.fromOffset(goal.X, goal.Y), Size = UDim2.fromOffset(18, 18) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.delay(0.56, function()
				coin:Destroy()
			end)
		end)
	end
end

return Effects
