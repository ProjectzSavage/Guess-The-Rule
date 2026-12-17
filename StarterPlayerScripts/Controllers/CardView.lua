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
	if uiAnimator and type(uiAnimator.SnapshotDesign) == "function" then uiAnimator.SnapshotDesign(card) end
	card.Name = "Card_" .. cardDTO.id
	if card:IsA("GuiButton") then card:SetAttribute("UIAnimatorNoScale", true) end
	for _, descendant in ipairs(card:GetDescendants()) do
		if descendant:IsA("GuiButton") then descendant:SetAttribute("UIAnimatorNoScale", true) end
	end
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
	local clickable = options == nil or options.clickable ~= false
	local isInteractive = false
	local hoverColorOriginal: Color3? = nil
	local hoverStrokeOriginal: number? = nil
	local hoverScale = getOrCreateScale(card, "HoverScale")
	local baseHoverScale = hoverScale:GetAttribute("BaseScale") or hoverScale.Scale
	local baseCardZ = card:GetAttribute("BaseZIndex") or card.ZIndex
	local overlayCandidate = findDescendant(card, { "StateOverlay" })
	local stateOverlay = if overlayCandidate and overlayCandidate:IsA("GuiObject") then overlayCandidate else nil
	local selectedStrokeCandidate = findDescendant(card, { "SelectedStroke" })
	local selectedStroke = if selectedStrokeCandidate and selectedStrokeCandidate:IsA("UIStroke") then selectedStrokeCandidate else nil
	local baseStrokeThickness = if selectedStroke then selectedStroke.Thickness else cardConfig.NormalStrokeThickness
	local baseStrokeTransparency = if selectedStroke then selectedStroke.Transparency else UI_VALUES.One
	local baseStrokeColor = if selectedStroke then selectedStroke.Color else cardConfig.DefaultStrokeColor
	local originalZIndexes: {[GuiObject]: number} = {}
	for _, descendant in ipairs(card:GetDescendants()) do
		if descendant:IsA("GuiObject") then originalZIndexes[descendant] = descendant:GetAttribute("BaseZIndex") or descendant.ZIndex end
	end

	if card:IsA("GuiButton") then
		clickTarget = card
	elseif clickable then
		for _, descendant in ipairs(card:GetDescendants()) do
			if descendant:IsA("GuiButton") then
				descendant.Active = false
				descendant.AutoButtonColor = false
			end
		end
		local hitArea = Instance.new("TextButton")
		hitArea.Name = "HitArea"
		hitArea.Text = ""
		hitArea.TextTransparency = 1
		hitArea.BackgroundTransparency = 1
		hitArea.BorderSizePixel = 0
		hitArea.AnchorPoint = Vector2.zero
		hitArea.Position = UDim2.fromScale(0, 0)
		hitArea.Size = UDim2.fromScale(1, 1)
		local maxCardZ = card.ZIndex
		for _, zIndex in pairs(originalZIndexes) do maxCardZ = math.max(maxCardZ, zIndex) end
		hitArea.ZIndex = math.min(10000, maxCardZ + 1)
		hitArea.AutoButtonColor = false
		hitArea.Selectable = false
		hitArea:SetAttribute("UIAnimatorNoScale", true)
		hitArea.Parent = card
		originalZIndexes[hitArea] = hitArea.ZIndex
		if uiAnimator and type(uiAnimator.SnapshotDesign) == "function" then uiAnimator.SnapshotDesign(hitArea) end
		clickTarget = hitArea
	else
		for _, descendant in ipairs(card:GetDescendants()) do
			if descendant:IsA("GuiButton") then
				descendant.Active = false
				descendant.AutoButtonColor = false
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

	local restoreStroke: () -> ()
	local function inputAllowed(): boolean
		return clickable and isInteractive and currentState == "Normal" and card.Parent ~= nil and card.Visible
	end

	local function animateHover()
		if Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true then
			hoverScale.Scale = baseHoverScale
			if selectedStroke then restoreStroke() end
			return
		end
		local hoverConfig = Config.UI.Hover
		local pressConfig = Config.UI.Press
		local scaleTarget = if isPressed then baseHoverScale * pressConfig.Scale
			elseif isHovered then baseHoverScale * hoverConfig.Scale
			else baseHoverScale
		local info = cardTweenInfo(if isPressed then pressConfig.Time else hoverConfig.Time)
		cancelTweens()
		addTween(hoverScale, info, { Scale = scaleTarget }, nil)
		if isHovered or isPressed then
			local target = if stateOverlay and stateOverlay.Visible then stateOverlay else card
			if hoverColorOriginal == nil then hoverColorOriginal = target.BackgroundColor3 end
			local amount = if isPressed then pressConfig.Brighten else hoverConfig.Brighten
			addTween(target, info, { BackgroundColor3 = hoverColorOriginal:Lerp(Config.UI.Colors.Text, amount) }, nil)
			if selectedStroke then
				if hoverStrokeOriginal == nil then hoverStrokeOriginal = selectedStroke.Thickness end
				local baseThickness = if isSelected then cardConfig.SelectedStrokeThickness else (hoverStrokeOriginal or baseStrokeThickness)
				addTween(selectedStroke, info, { Thickness = baseThickness + hoverConfig.StrokeBoost }, nil)
			end
		else
			if hoverColorOriginal ~= nil then
				local target = if stateOverlay and stateOverlay.Visible then stateOverlay else card
				addTween(target, info, { BackgroundColor3 = hoverColorOriginal }, nil)
				hoverColorOriginal = nil
			end
			hoverStrokeOriginal = nil
			restoreStroke()
		end
		applyZIndex(isHovered or isPressed)
	end

	restoreStroke = function()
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
	object.SetInteractive = function(_self: any, enabled: boolean)
		isInteractive = clickable and enabled == true
		if not isInteractive then
			isHovered = false
			isPressed = false
			cancelTweens()
			hoverScale.Scale = baseHoverScale
			if hoverColorOriginal ~= nil then
				local target = if stateOverlay and stateOverlay.Visible then stateOverlay else card
				target.BackgroundColor3 = hoverColorOriginal
				hoverColorOriginal = nil
			end
			hoverStrokeOriginal = nil
			restoreStroke()
			applyZIndex(false)
			if clickTarget and uiAnimator and type(uiAnimator.Cancel) == "function" then uiAnimator.Cancel(clickTarget) end
			local buttonScale = if clickTarget then clickTarget:FindFirstChild("ButtonScale") else nil
			if buttonScale and buttonScale:IsA("UIScale") then buttonScale.Scale = buttonScale:GetAttribute("BaseScale") or 1 end
		end
		if clickTarget then
			clickTarget.Active = isInteractive and currentState == "Normal"
			clickTarget.AutoButtonColor = isInteractive and currentState == "Normal"
		end
	end
	object.SetState = function(_self: any, state: string)
		cancelTweens()
		isHovered = false
		isPressed = false
		hoverColorOriginal = nil
		hoverStrokeOriginal = nil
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
			local enabled = clickable and isInteractive and state == "Normal"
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

	if clickTarget and clickable and uiAnimator and type(uiAnimator.BindButton) == "function" then
		uiAnimator.BindButton(clickTarget)
	end
	if clickTarget then
		clickTarget.Active = false
		clickTarget.AutoButtonColor = false
	end
	if clickTarget and clickable then
		table.insert(connections, clickTarget.Activated:Connect(function()
			if not destroyed and inputAllowed() then clickedEvent:Fire(cardDTO.id) end
		end))
		if UserInputService.MouseEnabled and not UserInputService.TouchEnabled then
			table.insert(connections, clickTarget.MouseEnter:Connect(function()
				if not inputAllowed() then return end
				isHovered = true
				animateHover()
			end))
			table.insert(connections, clickTarget.MouseLeave:Connect(function()
				isHovered = false
				isPressed = false
				animateHover()
			end))
		end
		table.insert(connections, clickTarget.MouseButton1Down:Connect(function()
			if not inputAllowed() then return end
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
