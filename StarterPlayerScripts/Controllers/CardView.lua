local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UI_VALUES = Config.UI.Values
local CardView = {}

local template: GuiObject? = nil
local uiAnimator: any = nil
local cardConfig = Config.UI.Card

local function cardTweenInfo(duration: number, flash: boolean?): TweenInfo
	local config = Config.UI.CardTween
	local actualDuration = if Config.UI.Enabled ~= true
		then UI_VALUES.Zero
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
		local found = root:FindFirstChild(name, true)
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

local function getOrCreateScale(parent: Instance, name: string): UIScale
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("UIScale") then return existing end
	local scale = Instance.new("UIScale")
	scale.Name = name
	scale.Scale = UI_VALUES.One
	scale.Parent = parent
	return scale
end

function CardView.Init(gui: ScreenGui)
	local templates = gui:FindFirstChild("Templates", true)
	local candidate = if templates then templates:FindFirstChild("CardTemplate") else nil
	if candidate and candidate:IsA("GuiObject") then
		template = candidate
	else
		template = nil
		warn(string.format("%s: GuessTheRuleGui.Templates.CardTemplate is missing or is not a GuiObject", Config.Game.DisplayName))
	end
end

function CardView.SetUIAnimator(animator: any)
	uiAnimator = animator
end

function CardView.Create(cardDTO: {[string]: any}, parent: Instance, options: {[string]: any}?): any
	if not template or not template.Parent then
		warn(string.format("%s: CardView.Create cannot clone CardTemplate", Config.Game.DisplayName))
		return nil
	end
	if type(cardDTO) ~= "table" or type(cardDTO.id) ~= "string" then return nil end

	local card = template:Clone()
	card.Name = "Card_" .. cardDTO.id
	card.Visible = true
	card.Parent = parent
	card:SetAttribute("CardId", cardDTO.id)
	setText(card, { "IconLabel", "CardIcon", "Icon" }, tostring(cardDTO.icon or ""))
	setText(card, { "NameLabel", "CardName", "NameText" }, tostring(cardDTO.name or ""))

	local clickedEvent = Instance.new("BindableEvent")
	local connections: {RBXScriptConnection} = {}
	local activeTweens: {Tween} = {}
	local destroyed = false
	local isHovered = false
	local isPressed = false
	local isSelected = options and options.selected == true or false
	local isLarge = options and options.Large == true or false
	local currentState = "Normal"
	card:SetAttribute("LargeCard", isLarge)
	local clickTarget: GuiButton? = nil
	local hoverScale = getOrCreateScale(card, "CardHoverScale")
	local baseHoverScale = hoverScale.Scale
	local baseCardZ = card.ZIndex
	local overlayCandidate = findDescendant(card, { "StateOverlay" })
	local stateOverlay = if overlayCandidate and overlayCandidate:IsA("GuiObject") then overlayCandidate else nil
	local selectedStrokeCandidate = findDescendant(card, { "SelectedStroke" })
	local selectedStroke = if selectedStrokeCandidate and selectedStrokeCandidate:IsA("UIStroke") then selectedStrokeCandidate else nil
	local baseStrokeThickness = if selectedStroke then selectedStroke.Thickness else cardConfig.NormalStrokeThickness
	local baseStrokeTransparency = if selectedStroke then selectedStroke.Transparency else UI_VALUES.One
	local baseStrokeColor = if selectedStroke then selectedStroke.Color else cardConfig.DefaultStrokeColor
	local originalZIndexes: {[GuiObject]: number} = {}
	for _, descendant in ipairs(card:GetDescendants()) do
		if descendant:IsA("GuiObject") then originalZIndexes[descendant] = descendant.ZIndex end
	end

	if card:IsA("GuiButton") then
		clickTarget = card
	else
		local candidate = findDescendant(card, { "CardButton", "ClickButton", "Button" })
		if candidate and candidate:IsA("GuiButton") then
			clickTarget = candidate
		else
			for _, descendant in ipairs(card:GetDescendants()) do
				if descendant:IsA("GuiButton") then
					clickTarget = descendant
					break
				end
			end
		end
	end

	local function addTween(object: Instance, info: TweenInfo, goals: {[string]: any}, completed: (() -> ())?)
		local tween = TweenService:Create(object, info, goals)
		table.insert(activeTweens, tween)
		tween.Completed:Once(function(playbackState)
			local index = table.find(activeTweens, tween)
			if index then table.remove(activeTweens, index) end
			if playbackState == Enum.PlaybackState.Completed and completed then completed() end
		end)
		tween:Play()
		return tween
	end

	local function cancelTweens()
		local tweens = table.clone(activeTweens)
		table.clear(activeTweens)
		for _, tween in ipairs(tweens) do tween:Cancel() end
	end

	local function applyZIndex(raised: boolean)
		card.ZIndex = baseCardZ + if raised then cardConfig.HoverZIndexBoost else UI_VALUES.Zero
		for object, zIndex in pairs(originalZIndexes) do
			if object.Parent then object.ZIndex = zIndex + if raised then cardConfig.HoverZIndexBoost else UI_VALUES.Zero end
		end
	end

	local function animateHover()
		if Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true then
			hoverScale.Scale = baseHoverScale
			return
		end
			local target = if isPressed
				then baseHoverScale * cardConfig.PressScale
				elseif isHovered
				then baseHoverScale * cardConfig.HoverScale
				else baseHoverScale
		addTween(hoverScale, cardTweenInfo(if isPressed then Config.UI.Press.Time else Config.UI.Hover.Time), { Scale = target }, nil)
	end

	local function restoreStroke()
		if not selectedStroke then return end
		selectedStroke.Thickness = if isSelected then cardConfig.SelectedStrokeThickness else baseStrokeThickness
		selectedStroke.Transparency = if isSelected then cardConfig.SelectedStrokeTransparency else baseStrokeTransparency
		selectedStroke.Color = if isSelected then cardConfig.SelectedStrokeColor else baseStrokeColor
	end

	local function setOverlay(color: Color3, transparency: number, visible: boolean)
		if not stateOverlay then return end
		stateOverlay.Visible = visible
		stateOverlay.BackgroundColor3 = color
		stateOverlay.BackgroundTransparency = transparency
	end

	local object: {[string]: any} = {}
	object.Instance = card
	object.GetGui = function(_self: any): GuiObject return card end
	object.Clicked = clickedEvent.Event
	object.CardId = cardDTO.id
	object.SetSelected = function(_self: any, selected: boolean)
		isSelected = selected
		if not selectedStroke then
			selectedStrokeCandidate = findDescendant(card, { "SelectedStroke" })
			selectedStroke = if selectedStrokeCandidate and selectedStrokeCandidate:IsA("UIStroke") then selectedStrokeCandidate else nil
		end
		if selectedStroke then
			cancelTweens()
			hoverScale.Scale = baseHoverScale
			if selected then
				selectedStroke.Transparency = UI_VALUES.One
				selectedStroke.Color = cardConfig.SelectedStrokeColor
				addTween(selectedStroke, cardTweenInfo(Config.UI.CardTween.Time), {
					Transparency = cardConfig.SelectedStrokeTransparency,
					Thickness = cardConfig.SelectedStrokeThickness,
				}, function()
					if uiAnimator and type(uiAnimator.Pulse) == "function" then uiAnimator.Pulse(card) end
				end)
			else
				addTween(selectedStroke, cardTweenInfo(Config.UI.CardTween.Time), {
					Transparency = baseStrokeTransparency,
					Thickness = baseStrokeThickness,
					Color = baseStrokeColor,
				}, nil)
			end
		end
	end
	object.SetState = function(_self: any, state: string)
		cancelTweens()
		hoverScale.Scale = baseHoverScale
		currentState = state
		local colors = {
			Normal = cardConfig.NormalColor,
			Valid = cardConfig.ValidColor,
			Invalid = cardConfig.InvalidColor,
			Locked = cardConfig.LockedColor,
			Dim = cardConfig.DimColor,
		}
		local color = colors[state] or cardConfig.NormalColor
		if state == "Valid" or state == "Invalid" then
			if stateOverlay then
				cancelTweens()
				setOverlay(if state == "Valid" then cardConfig.ValidColor else cardConfig.InvalidColor, UI_VALUES.One, true)
				addTween(stateOverlay, cardTweenInfo(cardConfig.FlashTime, true), {
					BackgroundTransparency = cardConfig.StateOverlayTransparency,
				}, function()
					addTween(stateOverlay, cardTweenInfo(Config.UI.CardTween.Time), {
						BackgroundTransparency = UI_VALUES.One,
					}, function() stateOverlay.Visible = false end)
				end)
			else
				addTween(card, cardTweenInfo(Config.UI.CardTween.Time), { BackgroundColor3 = color }, nil)
			end
		elseif state == "Locked" then
			cancelTweens()
			if stateOverlay then
				setOverlay(cardConfig.LockedFlashColor, UI_VALUES.One, true)
				addTween(stateOverlay, cardTweenInfo(cardConfig.FlashTime, true), {
					BackgroundTransparency = cardConfig.StateOverlayTransparency,
				}, function()
					card.BackgroundColor3 = cardConfig.LockedColor
					addTween(stateOverlay, cardTweenInfo(Config.UI.CardTween.Time), {
						BackgroundTransparency = UI_VALUES.One,
					}, function() stateOverlay.Visible = false end)
				end)
			else
				addTween(card, cardTweenInfo(cardConfig.FlashTime, true), { BackgroundColor3 = cardConfig.LockedFlashColor }, function()
					addTween(card, cardTweenInfo(Config.UI.CardTween.Time), { BackgroundColor3 = cardConfig.LockedColor }, nil)
				end)
			end
		elseif state == "Dim" then
			if stateOverlay then
				cancelTweens()
				setOverlay(cardConfig.DimColor, UI_VALUES.One, true)
				addTween(stateOverlay, cardTweenInfo(Config.UI.CardTween.Time), {
					BackgroundTransparency = cardConfig.DimTransparency,
				}, nil)
			else
				addTween(card, cardTweenInfo(Config.UI.CardTween.Time), { BackgroundColor3 = cardConfig.DimColor }, nil)
			end
		else
			if stateOverlay then stateOverlay.Visible = false end
			addTween(card, cardTweenInfo(Config.UI.CardTween.Time), { BackgroundColor3 = color }, nil)
		end
		if clickTarget then
			local enabled = state == "Normal"
			clickTarget.Active = enabled
			clickTarget.AutoButtonColor = enabled
		end
		restoreStroke()
	end
	object.Destroy = function()
		if destroyed then return end
		destroyed = true
		for _, connection in ipairs(connections) do connection:Disconnect() end
		table.clear(connections)
		cancelTweens()
		if uiAnimator and type(uiAnimator.Clear) == "function" then uiAnimator.Clear(card) end
		clickedEvent:Destroy()
		card:Destroy()
	end

	if clickTarget and uiAnimator and type(uiAnimator.BindButton) == "function" then
		uiAnimator.BindButton(clickTarget)
	end
	if clickTarget and options and options.clickable == false then
		clickTarget.Active = false
		clickTarget.AutoButtonColor = false
	elseif clickTarget then
		table.insert(connections, clickTarget.Activated:Connect(function()
			if not destroyed and currentState == "Normal" then clickedEvent:Fire(cardDTO.id) end
		end))
		if UserInputService.MouseEnabled and not UserInputService.TouchEnabled then
			table.insert(connections, clickTarget.MouseEnter:Connect(function()
				if currentState ~= "Normal" then return end
				isHovered = true
				applyZIndex(true)
				animateHover()
			end))
			table.insert(connections, clickTarget.MouseLeave:Connect(function()
				isHovered = false
				isPressed = false
				applyZIndex(false)
				animateHover()
			end))
		end
		table.insert(connections, clickTarget.MouseButton1Down:Connect(function()
			if currentState ~= "Normal" then return end
			isPressed = true
			animateHover()
		end))
		table.insert(connections, clickTarget.MouseButton1Up:Connect(function()
			isPressed = false
			animateHover()
		end))
	end
	table.insert(connections, card.Destroying:Connect(function()
		if uiAnimator and type(uiAnimator.Clear) == "function" then uiAnimator.Clear(card) end
	end))
	if isSelected then object.SetSelected(object, true) end
	return object
end

return CardView
