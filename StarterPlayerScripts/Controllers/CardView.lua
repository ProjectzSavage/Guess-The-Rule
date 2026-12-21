local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CardView = {}

local warnedTemplateMissing = false
local uiAnimator: any = nil
local soundController: any = nil
local roundUI: any = nil
local cardConfig = Config.UI.Card
local scaleStates: {[GuiObject]: any} = setmetatable({}, { __mode = "k" })
local ghostSnapshots: {[GuiObject]: any} = setmetatable({}, { __mode = "k" })

local function alive(inst: any): any?
	if typeof(inst) ~= "Instance" then return nil end
	local ok, parent = pcall(function() return inst.Parent end)
	if ok and parent ~= nil then return inst end
	return nil
end

local function instanceCardId(inst: any): any
	local object = alive(inst)
	if not object then return nil end
	local ok, value = pcall(function() return object:GetAttribute("CardId") end)
	return if ok then value else nil
end

local function guardTrip(cardId: any, reason: string, instances: {[string]: any}?)
	if Config.Debug.CardFocus ~= true then return end
	local states = {}
	for name, inst in pairs(instances or {}) do
		local status = if typeof(inst) ~= "Instance" then "nil" else if alive(inst) then "live" else "dead"
		table.insert(states, name .. "=" .. status)
	end
	table.sort(states)
	print(string.format("%s: [CardFocus] CardView guard cardId=%s reason=%s instances={%s}\n%s", Config.Game.DisplayName, tostring(cardId), reason, table.concat(states, ","), debug.traceback()))
end

local function cardTemplate(): GuiObject?
	if not roundUI or type(roundUI.GetCardTemplate) ~= "function" then return nil end
	local ok, result = pcall(roundUI.GetCardTemplate)
	local object = if ok then alive(result) else nil
	return if object and object:IsA("GuiObject") then object else nil
end

local function cardTweenInfo(duration: number, flash: boolean?): TweenInfo
	local config = Config.UI.CardTween
	local actualDuration = if Config.UI.Enabled ~= true
		then 0
		elseif Config.UI.ReducedMotion == true
		then Config.UI.ReducedMotionTime
		else duration
	local easingStyle = if Config.UI.ReducedMotion == true and Config.UI.Enabled == true
		then Config.UI.Reduced.Style
		elseif flash
		then config.FlashStyle
		else config.Style
	local easingDirection = if Config.UI.ReducedMotion == true and Config.UI.Enabled == true
		then Config.UI.Reduced.OpenDirection
		elseif flash
		then config.FlashDirection
		else config.Direction
	return TweenInfo.new(actualDuration, easingStyle, easingDirection)
end

local function findDescendant(root: Instance, names: {string}): Instance?
	for _, name in ipairs(names) do
		local found = root:FindFirstChild(name)
		if found then return found end
	end
	return nil
end

local function setText(root: Instance, names: {string}, value: string)
	local object = findDescendant(root, names)
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = value
	end
end

local function safeDesignValue(object: Instance, attribute: string, fallback: any): any
	local value = object:GetAttribute(attribute)
	return if value ~= nil then value else fallback
end

local function cancelTween(tween: Tween?)
	if tween then pcall(function() tween:Cancel() end) end
end

local function setBaseZIndexes(card: GuiObject, raised: boolean, baseZIndexes: {[GuiObject]: number})
	local boost = if raised then cardConfig.HoverZIndexBoost else 0
	for object, baseZ in pairs(baseZIndexes) do
		local live = alive(object)
		if live then live.ZIndex = baseZ + boost end
	end
end

function CardView.ApplyScale(card: GuiObject, animate: boolean?, duration: number?)
	local liveCard = alive(card)
	local state = if liveCard then scaleStates[liveCard] else nil
	local scale = if state then alive(state.Scale) else nil
	if not state or not scale or not scale:IsA("UIScale") then
		guardTrip(if liveCard then liveCard:GetAttribute("CardId") else nil, "ApplyScale missing/dead scale state", { card = liveCard, scale = if state then state.Scale else nil })
		return
	end
	cancelTween(state.Tween)
	state.Tween = nil
	local factor = state.BaseScale * state.Factors.Hover * state.Factors.Press * state.Factors.Hide
	if animate == true and Config.UI.Enabled == true then
		local tween = TweenService:Create(scale, cardTweenInfo(duration or Config.UI.CardTween.Time), { Scale = factor })
		state.Tween = tween
		tween.Completed:Once(function()
			if state.Tween == tween then state.Tween = nil end
		end)
		tween:Play()
	else
		scale.Scale = factor
	end
end

function CardView.SetCardGhostHidden(view: any, hidden: boolean)
	local candidate = if typeof(view) == "Instance" then view else if type(view) == "table" then view.Instance else nil
	local card = alive(candidate)
	if not card or not card:IsA("GuiObject") then
		guardTrip(if type(view) == "table" then instanceCardId(view.Instance) else instanceCardId(candidate), "SetCardGhostHidden missing/dead card", { card = candidate })
		return
	end
	local clickTargetRaw = if type(view) == "table" then view.ClickTarget else if card:IsA("GuiButton") then card else nil
	local clickTarget = alive(clickTargetRaw)
	if hidden then
		if ghostSnapshots[card] then return end
		local snapshot = { Values = {}, HitActive = nil, HitInteractable = nil, HitAutoButtonColor = nil }
		local objects: {Instance} = { card }
		for _, descendant in ipairs(card:GetDescendants()) do table.insert(objects, descendant) end
		for _, object in ipairs(objects) do
			local properties: {string} = {}
			if object:IsA("GuiObject") then table.insert(properties, "BackgroundTransparency") end
			if object:IsA("CanvasGroup") then table.insert(properties, "GroupTransparency") end
			if object:IsA("ImageLabel") or object:IsA("ImageButton") then table.insert(properties, "ImageTransparency") end
			if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
				table.insert(properties, "TextTransparency")
				table.insert(properties, "TextStrokeTransparency")
			end
			if object:IsA("UIStroke") then table.insert(properties, "Transparency") end
			for _, property in ipairs(properties) do
				local attribute = if property == "BackgroundTransparency" then "BaseBackgroundTransparency"
					elseif property == "GroupTransparency" then "BaseGroupTransparency"
					elseif property == "ImageTransparency" then "BaseImageTransparency"
					elseif property == "TextTransparency" then "BaseTextTransparency"
					elseif property == "TextStrokeTransparency" then "BaseTextStrokeTransparency"
					else "BaseStrokeTransparency"
				local baseValue = object:GetAttribute(attribute)
				local ok, currentValue = pcall(function() return (object :: any)[property] end)
				if ok and type(currentValue) == "number" then
					local values = snapshot.Values[object]
					if not values then values = {}; snapshot.Values[object] = values end
					values[property] = if type(baseValue) == "number" then baseValue else currentValue
					pcall(function() (object :: any)[property] = 1 end)
				end
			end
		end
		if clickTarget and clickTarget:IsA("GuiObject") then
			snapshot.HitActive = clickTarget.Active
			pcall(function() snapshot.HitInteractable = clickTarget.Interactable end)
			if clickTarget:IsA("GuiButton") then snapshot.HitAutoButtonColor = clickTarget.AutoButtonColor end
			clickTarget.Active = false
			pcall(function() clickTarget.Interactable = false end)
		end
		ghostSnapshots[card] = snapshot
		if Config.Debug.CardFocus == true then
			for object, values in pairs(snapshot.Values) do
				for property in pairs(values) do
					local ok, value = pcall(function() return (object :: any)[property] end)
					if ok and type(value) == "number" and value < 0.999 then
						warn(string.format("%s: hidden card descendant still renders: %s.%s=%s", Config.Game.DisplayName, object:GetFullName(), property, tostring(value)))
					end
				end
			end
		end
	else
		local snapshot = ghostSnapshots[card]
		if not snapshot then return end
		for object, values in pairs(snapshot.Values) do
			if alive(object) then
				for property, fallback in pairs(values) do
					local attribute = if property == "BackgroundTransparency" then "BaseBackgroundTransparency"
						elseif property == "GroupTransparency" then "BaseGroupTransparency"
						elseif property == "ImageTransparency" then "BaseImageTransparency"
						elseif property == "TextTransparency" then "BaseTextTransparency"
						elseif property == "TextStrokeTransparency" then "BaseTextStrokeTransparency"
						else "BaseStrokeTransparency"
					local baseValue = object:GetAttribute(attribute)
					pcall(function() (object :: any)[property] = if type(baseValue) == "number" then baseValue else fallback end)
				end
			end
		end
		if clickTarget and alive(clickTarget) then
			clickTarget.Active = if snapshot.HitActive == nil then true else snapshot.HitActive
			if snapshot.HitInteractable ~= nil then pcall(function() clickTarget.Interactable = snapshot.HitInteractable end) end
			if clickTarget:IsA("GuiButton") and snapshot.HitAutoButtonColor ~= nil then clickTarget.AutoButtonColor = snapshot.HitAutoButtonColor end
		end
		ghostSnapshots[card] = nil
	end
end

function CardView.Init(gui: ScreenGui)
	local templates = gui:FindFirstChild("Templates")
	local candidate = if templates then templates:FindFirstChild("CardTemplate") else nil
	if not candidate or not candidate:IsA("GuiObject") then
		if not warnedTemplateMissing then
			warnedTemplateMissing = true
			warn(string.format("%s: GuessTheRuleGui.Templates.CardTemplate is missing or is not a GuiObject", Config.Game.DisplayName))
		end
	end
end

function CardView.SetRoundUI(controller: any)
	roundUI = controller
end

function CardView.Shake(view: any)
	local card = if typeof(view) == "Instance" and view:IsA("GuiObject") then view else view and view.Instance
	card = alive(card)
	if not card or not card:IsA("GuiObject") then
		guardTrip(instanceCardId(card), "Shake missing/dead card", { card = card })
		return
	end
	local base = card.Position
	if soundController and type(soundController.Play) == "function" then soundController.Play("Error") end
	local offset = math.max(2, math.floor((tonumber(Config.UI.Shake.Offset) or 8) * 0.35))
	local original = base
	for _, direction in ipairs({-1, 1, -1, 1, 0}) do
		local target = UDim2.new(base.X.Scale, base.X.Offset + offset * direction, base.Y.Scale, base.Y.Offset)
		local tween = TweenService:Create(card, cardTweenInfo(0.035), { Position = target })
		tween:Play()
		tween.Completed:Wait()
		if not alive(card) then return end
	end
	card.Position = original
end

function CardView.SetUIAnimator(animator: any)
	uiAnimator = animator
end

function CardView.SetSoundController(controller: any)
	soundController = controller
end

local function copyGuiProperties(source: GuiObject, target: GuiObject, properties: {string})
	for _, property in ipairs(properties) do
		pcall(function() (target :: any)[property] = (source :: any)[property] end)
	end
end

local function makeStaticButtonRoot(source: GuiButton): Frame
	local wrapper = Instance.new("Frame")
	copyGuiProperties(source, wrapper, {
		"AnchorPoint", "Position", "Size", "Rotation", "ZIndex", "LayoutOrder",
		"BackgroundColor3", "BackgroundTransparency", "BorderColor3", "BorderSizePixel",
		"ClipsDescendants", "Visible", "SizeConstraint", "AutomaticSize",
	})
	if source:IsA("TextButton") and source.Text ~= "" then
		local label = Instance.new("TextLabel")
		label.Name = "FocusButtonText"
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		label.Size = UDim2.fromScale(1, 1)
		label.Position = UDim2.fromScale(0, 0)
		label.ZIndex = source.ZIndex
		for _, property in ipairs({ "Text", "TextColor3", "TextTransparency", "TextStrokeColor3", "TextStrokeTransparency", "TextSize", "Font", "FontFace", "TextScaled", "TextWrapped", "TextXAlignment", "TextYAlignment", "RichText", "LineHeight" }) do
			pcall(function() (label :: any)[property] = (source :: any)[property] end)
		end
		label.Parent = wrapper
	elseif source:IsA("ImageButton") and source.Image ~= "" then
		local image = Instance.new("ImageLabel")
		image.Name = "FocusButtonImage"
		image.BackgroundTransparency = 1
		image.BorderSizePixel = 0
		image.Size = UDim2.fromScale(1, 1)
		image.Position = UDim2.fromScale(0, 0)
		image.ZIndex = source.ZIndex
		for _, property in ipairs({ "Image", "ImageColor3", "ImageTransparency", "ImageRectOffset", "ImageRectSize", "ResampleMode", "ScaleType", "SliceCenter", "SliceScale", "TileSize" }) do
			pcall(function() (image :: any)[property] = (source :: any)[property] end)
		end
		image.Parent = wrapper
	end
	for _, child in ipairs(source:GetChildren()) do child.Parent = wrapper end
	source:Destroy()
	return wrapper
end

function CardView.Create(cardDTO: {[string]: any}, parent: Instance, options: {[string]: any}?): any
	local template = cardTemplate()
	if not template then
		if Config.Debug.CardFocus == true then
			guardTrip(if type(cardDTO) == "table" then cardDTO.id else nil, "CardTemplate accessor returned nil/dead instance", { roundUI = roundUI })
		else
			warn(string.format("%s: CardView.Create cannot resolve GuessTheRuleGui.Templates.CardTemplate through RoundUI.GetCardTemplate", Config.Game.DisplayName))
		end
		return nil
	end
	if type(cardDTO) ~= "table" or type(cardDTO.id) ~= "string" then return nil end

	local focusClone = options ~= nil and options.FocusClone == true
	local card: GuiObject = template:Clone()
	if focusClone and card:IsA("GuiButton") then card = makeStaticButtonRoot(card) end
	if uiAnimator and type(uiAnimator.SnapshotDesign) == "function" then uiAnimator.SnapshotDesign(card) end
	local scaleBase = 1
	if not focusClone then
		local authoredScale = card:FindFirstChild("CardScale")
		if not authoredScale or not authoredScale:IsA("UIScale") then
			authoredScale = card:FindFirstChildWhichIsA("UIScale", true)
		end
		if authoredScale and authoredScale:IsA("UIScale") then scaleBase = authoredScale.Scale end
	end
	local toRemove: {Instance} = {}
	for _, descendant in ipairs(card:GetDescendants()) do
		if descendant:IsA("UIScale") or (focusClone and (descendant:IsA("GuiButton") or descendant:IsA("TextBox"))) then table.insert(toRemove, descendant) end
	end
	for _, descendant in ipairs(toRemove) do descendant:Destroy() end
	local cardScale: UIScale? = nil
	if not focusClone then
		cardScale = Instance.new("UIScale")
		cardScale.Name = "CardScale"
		cardScale.Scale = scaleBase
		cardScale:SetAttribute("BaseScale", scaleBase)
		cardScale.Parent = card
	end

	card.Name = "Card_" .. cardDTO.id
	card:SetAttribute("CardId", cardDTO.id)
	card:SetAttribute("LargeCard", options ~= nil and options.Large == true)
	card:SetAttribute("UIAnimatorSkipBind", true)
	card.Visible = true
	setText(card, { "IconLabel", "CardIcon", "Icon" }, tostring(cardDTO.icon or ""))
	setText(card, { "NameLabel", "CardName", "NameText" }, tostring(cardDTO.name or ""))

	local clickedEvent = Instance.new("BindableEvent")
	local connections: {RBXScriptConnection} = {}
	local visualTweens: {Tween} = {}
	local destroyed = false
	local hovered = false
	local pressed = false
	local pointerInside = false
	local mouseHoverEnabled = UserInputService.MouseEnabled and not UserInputService.TouchEnabled
	local selected = options ~= nil and options.selected == true
	local hoverBaseColor: Color3? = nil
	local clickable = options == nil or options.clickable ~= false
	local gridGate = if options and type(options.IsGridInteractive) == "function" then options.IsGridInteractive else function() return false end
	local currentState = "Normal"
	local hitTarget: GuiButton? = nil
	local stateOverlayCandidate = findDescendant(card, { "StateOverlay" })
	local stateOverlay = if stateOverlayCandidate and stateOverlayCandidate:IsA("GuiObject") then stateOverlayCandidate else nil
	local selectedStrokeCandidate = findDescendant(card, { "SelectedStroke" })
	local selectedStroke = if selectedStrokeCandidate and selectedStrokeCandidate:IsA("UIStroke") then selectedStrokeCandidate else nil
	local baseStrokeThickness = if selectedStroke then safeDesignValue(selectedStroke, "BaseStrokeThickness", selectedStroke.Thickness) else cardConfig.NormalStrokeThickness
	local baseStrokeTransparency = if selectedStroke then safeDesignValue(selectedStroke, "BaseStrokeTransparency", selectedStroke.Transparency) else 1
	local baseStrokeColor = if selectedStroke then safeDesignValue(selectedStroke, "BaseStrokeColor", selectedStroke.Color) else cardConfig.DefaultStrokeColor
	local baseBackground = safeDesignValue(card, "BaseBackgroundColor", card.BackgroundColor3)
	local baseZIndexes: {[GuiObject]: number} = {}
	local cardObjects: {Instance} = { card }
	for _, descendant in ipairs(card:GetDescendants()) do table.insert(cardObjects, descendant) end
	for _, object in ipairs(cardObjects) do
		if object:IsA("GuiObject") then
			baseZIndexes[object] = safeDesignValue(object, "BaseZIndex", object.ZIndex)
			if focusClone or object ~= card then
				object.Active = false
				object.Interactable = false
				pcall(function() object.Selectable = false end)
			end
			if object:IsA("GuiButton") then
				object:SetAttribute("UIAnimatorSkipBind", true)
				object.AutoButtonColor = false
			end
		end
	end

	if focusClone then
		hitTarget = nil
	elseif card:IsA("GuiButton") then
		hitTarget = card
	else
		local hitArea = Instance.new("TextButton")
		hitArea.Name = "HitArea"
		hitArea.Text = ""
		hitArea.TextTransparency = 1
		hitArea.BackgroundTransparency = 1
		hitArea.BorderSizePixel = 0
		hitArea.AnchorPoint = Vector2.zero
		hitArea.Position = UDim2.fromScale(0, 0)
		hitArea.Size = UDim2.fromScale(1, 1)
		local maxZ = card.ZIndex
		for _, baseZ in pairs(baseZIndexes) do maxZ = math.max(maxZ, baseZ) end
		hitArea.ZIndex = maxZ + 1
		hitArea.Active = true
		hitArea.Interactable = true
		hitArea.AutoButtonColor = false
		hitArea.Selectable = false
		hitArea:SetAttribute("UIAnimatorSkipBind", true)
		if uiAnimator and type(uiAnimator.SnapshotDesign) == "function" then uiAnimator.SnapshotDesign(hitArea) end
		hitArea.Parent = card
		baseZIndexes[hitArea] = hitArea.ZIndex
		hitTarget = hitArea
	end
	if hitTarget then
		hitTarget.Active = true
		hitTarget.Interactable = true
		hitTarget.AutoButtonColor = false
	end

	local scaleState = {
		Scale = cardScale,
		BaseScale = scaleBase,
		Factors = { Hover = 1, Press = 1, Hide = 1 },
		Tween = nil,
	}
	scaleStates[card] = scaleState

	local function cancelVisualTweens()
		local current = table.clone(visualTweens)
		table.clear(visualTweens)
		for _, tween in ipairs(current) do cancelTween(tween) end
	end

	local function tweenVisual(object: Instance, goals: {[string]: any}, duration: number?, onDone: (() -> ())?)
		local tween = TweenService:Create(object, cardTweenInfo(duration or Config.UI.CardTween.Time), goals)
		table.insert(visualTweens, tween)
		tween.Completed:Once(function(playbackState)
			local index = table.find(visualTweens, tween)
			if index then table.remove(visualTweens, index) end
			if playbackState == Enum.PlaybackState.Completed and onDone then onDone() end
		end)
		tween:Play()
		return tween
	end

	local function applyPointerScale(animate: boolean)
		if focusClone or not alive(card) or not card:IsDescendantOf(parent) then return end
		local state = scaleStates[card]
		local scale = if state then alive(state.Scale) else nil
		if not state or not scale or not scale:IsA("UIScale") or not scale:IsDescendantOf(card) then return end
		state.Factors.Hover = if hovered then Config.UI.Hover.Scale else 1
		state.Factors.Press = if pressed then Config.UI.Press.Scale else 1
		CardView.ApplyScale(card, animate, if pressed then Config.UI.Press.Time else Config.UI.Hover.Time)
	end

	local function restoreHoverVisual(animate: boolean)
		local background = hoverBaseColor or baseBackground
		if alive(card) then
			if animate then tweenVisual(card, { BackgroundColor3 = background }, Config.UI.Hover.Time)
			else card.BackgroundColor3 = background end
		end
		hoverBaseColor = nil
		if selectedStroke then
			local thickness = if selected then cardConfig.SelectedStrokeThickness else baseStrokeThickness
			if animate then tweenVisual(selectedStroke, { Thickness = thickness }, Config.UI.Hover.Time)
			else selectedStroke.Thickness = thickness end
		end
		setBaseZIndexes(card, false, baseZIndexes)
	end

	local function applyHoverVisual()
		if hoverBaseColor == nil then hoverBaseColor = card.BackgroundColor3 end
		local amount = if pressed then Config.UI.Press.Brighten else Config.UI.Hover.Brighten
		local targetColor = (hoverBaseColor :: Color3):Lerp(Config.UI.Colors.Text, math.clamp(amount, 0, 1))
		tweenVisual(card, { BackgroundColor3 = targetColor }, if pressed then Config.UI.Press.Time else Config.UI.Hover.Time)
		if selectedStroke then
			local baseThickness = if selected then cardConfig.SelectedStrokeThickness else baseStrokeThickness
			tweenVisual(selectedStroke, { Thickness = baseThickness + Config.UI.Hover.StrokeBoost }, if pressed then Config.UI.Press.Time else Config.UI.Hover.Time)
		end
		setBaseZIndexes(card, true, baseZIndexes)
	end

	local function isGridInteractive(): boolean
		return clickable and gridGate()
	end

	local object: {[string]: any} = {}
	object.Instance = card
	object.GetGui = function(_self: any): GuiObject return card end
	object.ClickTarget = hitTarget
	object.Clicked = clickedEvent.Event
	object.CardId = cardDTO.id
	object.ApplyScale = function(_self: any, animate: boolean?, duration: number?) CardView.ApplyScale(card, animate, duration) end
	object.SetScaleFactor = function(_self: any, factorName: string, value: number, animate: boolean?, duration: number?)
		if not alive(card) then guardTrip(cardDTO.id, "SetScaleFactor card unavailable", { card = card }); return end
		local current = scaleStates[card]
		if not current or current.Factors[factorName] == nil then return end
		if not alive(current.Scale) then guardTrip(cardDTO.id, "SetScaleFactor scale unavailable", { card = card, scale = current.Scale }); return end
		current.Factors[factorName] = math.max(0, value)
		CardView.ApplyScale(card, animate, duration)
	end
	object.ClearHoverPress = function(_self: any)
		if not alive(card) then guardTrip(cardDTO.id, "ClearHoverPress card unavailable", { card = card }); return end
		local hadPointerVisual = hovered or pressed or hoverBaseColor ~= nil
		hovered = false
		pressed = false
		applyPointerScale(false)
		if hadPointerVisual then restoreHoverVisual(false) end
		if not hadPointerVisual then setBaseZIndexes(card, false, baseZIndexes) end
	end
	object.SetState = function(_self: any, state: string, immediate: boolean?)
		if not alive(card) then guardTrip(cardDTO.id, "SetState card unavailable", { card = card }); return end
		local liveOverlay = alive(stateOverlay)
		local liveStroke = alive(selectedStroke)
		currentState = state
		hovered = false
		pressed = false
		hoverBaseColor = nil
		applyPointerScale(false)
		local colors = {
			Normal = cardConfig.NormalColor,
			Valid = cardConfig.ValidColor,
			Invalid = cardConfig.InvalidColor,
			Locked = cardConfig.LockedColor,
			Dim = cardConfig.DimColor,
		}
		local color = colors[state] or cardConfig.NormalColor
		cancelVisualTweens()
		if liveOverlay then
			if state == "Dim" then
				liveOverlay.Visible = true
				liveOverlay.BackgroundColor3 = cardConfig.DimColor
				liveOverlay.BackgroundTransparency = cardConfig.DimTransparency
			elseif state == "Valid" or state == "Invalid" or state == "Locked" then
				liveOverlay.Visible = true
				liveOverlay.BackgroundColor3 = if state == "Valid" then cardConfig.ValidColor
					elseif state == "Invalid" then cardConfig.InvalidColor
					else cardConfig.LockedFlashColor
				liveOverlay.BackgroundTransparency = 1
				if immediate or Config.UI.Enabled ~= true then
					liveOverlay.Visible = false
					if state == "Locked" then card.BackgroundColor3 = cardConfig.LockedColor end
				else
					local flashColor = liveOverlay.BackgroundColor3
					tweenVisual(liveOverlay, { BackgroundTransparency = cardConfig.StateOverlayTransparency }, cardConfig.FlashTime, function()
						if currentState ~= state or not liveOverlay or not alive(liveOverlay) then return end
						if state == "Locked" then card.BackgroundColor3 = cardConfig.LockedColor end
					tweenVisual(liveOverlay, { BackgroundTransparency = 1 }, Config.UI.CardTween.Time, function()
						if currentState == state and alive(liveOverlay) then liveOverlay.Visible = false end
					end)
				end)
					liveOverlay.BackgroundColor3 = flashColor
				end
			else
				card.BackgroundColor3 = color
				liveOverlay.Visible = false
				liveOverlay.BackgroundTransparency = 1
			end
		elseif state == "Valid" or state == "Invalid" then
			if immediate then card.BackgroundColor3 = color else tweenVisual(card, { BackgroundColor3 = color }) end
		elseif state == "Locked" then
			if immediate then card.BackgroundColor3 = cardConfig.LockedColor else tweenVisual(card, { BackgroundColor3 = cardConfig.LockedFlashColor }, cardConfig.FlashTime, function()
				if currentState == state then tweenVisual(card, { BackgroundColor3 = cardConfig.LockedColor }) end
			end) end
		else
			if immediate then card.BackgroundColor3 = color else tweenVisual(card, { BackgroundColor3 = color }) end
		end
		if alive(hitTarget) then
			hitTarget.Active = true
			hitTarget.Interactable = true
		end
		if liveStroke then
			liveStroke.Thickness = if selected then cardConfig.SelectedStrokeThickness else baseStrokeThickness
			liveStroke.Transparency = if selected then cardConfig.SelectedStrokeTransparency else baseStrokeTransparency
			liveStroke.Color = if selected then cardConfig.SelectedStrokeColor else baseStrokeColor
		end
	end
	object.SetSelected = function(_self: any, value: boolean, immediate: boolean?)
		if not alive(card) then guardTrip(cardDTO.id, "SetSelected card unavailable", { card = card }); return end
		selected = value
		local liveStroke = alive(selectedStroke)
		if liveStroke then
			local goals = if selected then {
				Thickness = cardConfig.SelectedStrokeThickness,
				Transparency = cardConfig.SelectedStrokeTransparency,
				Color = cardConfig.SelectedStrokeColor,
			} else {
				Thickness = baseStrokeThickness,
				Transparency = baseStrokeTransparency,
				Color = baseStrokeColor,
			}
			cancelVisualTweens()
			if immediate then
				for property, value in pairs(goals) do (liveStroke :: any)[property] = value end
			else
				tweenVisual(liveStroke, goals)
			end
		end
	end
	object.RestoreGridState = function(_self: any)
		if not alive(card) then guardTrip(cardDTO.id, "RestoreGridState card unavailable", { card = card }); return end
		cancelVisualTweens()
		local current = scaleStates[card]
		if current then
			current.Factors.Hover = 1
			current.Factors.Press = 1
			current.Factors.Hide = 1
			CardView.ApplyScale(card, false)
		end
		if uiAnimator and type(uiAnimator.Cancel) == "function" then uiAnimator.Cancel(card) end
		if uiAnimator and type(uiAnimator.RestoreDesign) == "function" then uiAnimator.RestoreDesign(card) end
		card.Visible = true
		setBaseZIndexes(card, false, baseZIndexes)
		if alive(hitTarget) then
			hitTarget.Active = true
			hitTarget.Interactable = true
			hitTarget.AutoButtonColor = false
		end
		for _, child in ipairs(card:GetDescendants()) do
			if child:IsA("GuiObject") and child ~= hitTarget then
				child.Active = false
				child.Interactable = false
			end
		end
		object.SetState(object, "Normal", true)
		object.SetSelected(object, false, true)
		if current then CardView.ApplyScale(card, false) end
	end
	object.IsHitTargetReady = function(_self: any): boolean
		return alive(hitTarget) ~= nil and hitTarget.Active and hitTarget.Interactable and alive(card) ~= nil and card.Visible
	end
	object.IsScaleReset = function(_self: any): boolean
		local current = scaleStates[card]
		local scale = if current then alive(current.Scale) else nil
		return scale ~= nil and scale:IsA("UIScale") and math.abs(scale.Scale - current.BaseScale) <= 0.001
	end
	object.IsZIndexReset = function(_self: any): boolean
		for guiObject, baseZ in pairs(baseZIndexes) do
			if alive(guiObject) and guiObject.ZIndex ~= baseZ then return false end
		end
		return true
	end
	object.BaseZIndex = baseZIndexes[card]
	object.Destroy = function()
		if destroyed then return end
		destroyed = true
		for _, connection in ipairs(connections) do connection:Disconnect() end
		table.clear(connections)
		cancelVisualTweens()
		local current = scaleStates[card]
		if current then cancelTween(current.Tween); scaleStates[card] = nil end
		if uiAnimator and type(uiAnimator.Clear) == "function" then uiAnimator.Clear(card) end
		clickedEvent:Destroy()
		if alive(card) then card:Destroy() end
	end

	if hitTarget and clickable then
		if mouseHoverEnabled then
			table.insert(connections, RunService.Heartbeat:Connect(function()
				if destroyed or not pointerInside then return end
				if not isGridInteractive() then
					if hovered or pressed then
						hovered = false
						pressed = false
						applyPointerScale(false)
						restoreHoverVisual(false)
					end
				elseif not hovered then
					hovered = true
					applyPointerScale(true)
					applyHoverVisual()
					if soundController and type(soundController.PlayHover) == "function" then soundController.PlayHover(hitTarget) end
				end
			end))
		end
		table.insert(connections, hitTarget.Activated:Connect(function(inputObject: InputObject?)
			if Config.Debug.CardFocus == true then print(string.format("%s: Card Activated id=%s", Config.Game.DisplayName, cardDTO.id)) end
			if Config.Debug.GuiHit == true then
				local point = if inputObject and typeof(inputObject.Position) == "Vector3"
					then Vector2.new(inputObject.Position.X, inputObject.Position.Y)
					else UserInputService:GetMouseLocation()
					local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
				if playerGui then
					local stack = playerGui:GetGuiObjectsAtPosition(math.floor(point.X), math.floor(point.Y))
					print(string.format("%s: GuiHit at %.0f,%.0f (%d objects)", Config.Game.DisplayName, point.X, point.Y, #stack))
					for index = 1, math.min(5, #stack) do
						local target = stack[index]
						print(string.format("  %d %s Active=%s Visible=%s ZIndex=%d", index, target:GetFullName(), tostring(target.Active), tostring(target.Visible), target.ZIndex))
					end
				end
			end
			if isGridInteractive() then
				clickedEvent:Fire(card:GetAttribute("CardId"))
			end
		end))
		if mouseHoverEnabled then
			table.insert(connections, hitTarget.MouseEnter:Connect(function()
				if Config.Debug.CardFocus == true then print(string.format("%s: Card MouseEnter id=%s", Config.Game.DisplayName, cardDTO.id)) end
				pointerInside = true
				if not isGridInteractive() then return end
				hovered = true
				applyPointerScale(true)
				applyHoverVisual()
				if soundController and type(soundController.PlayHover) == "function" then soundController.PlayHover(hitTarget) end
			end))
			table.insert(connections, hitTarget.MouseLeave:Connect(function()
				if Config.Debug.CardFocus == true then print(string.format("%s: Card MouseLeave id=%s", Config.Game.DisplayName, cardDTO.id)) end
				pointerInside = false
				local hadPointerVisual = hovered or pressed or hoverBaseColor ~= nil
				hovered = false
				pressed = false
				applyPointerScale(true)
				if hadPointerVisual then restoreHoverVisual(true) end
			end))
		end
		table.insert(connections, hitTarget.MouseButton1Down:Connect(function()
			if not isGridInteractive() then return end
			pressed = true
			applyPointerScale(true)
			applyHoverVisual()
		end))
		table.insert(connections, hitTarget.MouseButton1Up:Connect(function()
			pressed = false
			applyPointerScale(true)
			if hovered and isGridInteractive() then applyHoverVisual() else restoreHoverVisual(true) end
		end))
	end
	table.insert(connections, card.Destroying:Connect(function()
		local current = scaleStates[card]
		if current then cancelTween(current.Tween); scaleStates[card] = nil end
	end))
	local liveParent = alive(parent)
	if not liveParent then
		guardTrip(cardDTO.id, "Create parent unavailable", { parent = parent, card = card })
		card:Destroy()
		return nil
	end
	card.Parent = liveParent
	if selected then object.SetSelected(object, true) end
	return object
end

return CardView
