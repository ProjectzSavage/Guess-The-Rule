-- SCRIPT NAME: CardView
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: StarterPlayer.StarterPlayerScripts.Controllers.CardView

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local CardView = {}

local template: GuiObject? = nil
local COLORS = {
	Normal = Color3.fromRGB(38, 48, 68),
	Valid = Color3.fromRGB(38, 112, 76),
	Invalid = Color3.fromRGB(128, 55, 60),
	Locked = Color3.fromRGB(56, 89, 150),
	Dim = Color3.fromRGB(34, 37, 45),
}

local function findDescendant(root: Instance, names: {string}): Instance?
	for _, name in ipairs(names) do
		local found = root:FindFirstChild(name, true)
		if found then
			return found
		end
	end
	return nil
end

local function setText(root: Instance, names: {string}, value: string)
	local object = findDescendant(root, names)
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = value
	end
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

function CardView.Create(cardDTO: {[string]: any}, parent: Instance, options: {[string]: any}?): any
	if not template or not template.Parent then
		warn(string.format("%s: CardView.Create cannot clone CardTemplate", Config.Game.DisplayName))
		return nil
	end
	if type(cardDTO) ~= "table" or type(cardDTO.id) ~= "string" then
		return nil
	end

	local card = template:Clone()
	card.Name = "Card_" .. cardDTO.id
	card.Visible = true
	card.Parent = parent
	card:SetAttribute("CardId", cardDTO.id)
	setText(card, { "IconLabel", "CardIcon", "Icon" }, tostring(cardDTO.icon or ""))
	setText(card, { "NameLabel", "CardName", "NameText" }, tostring(cardDTO.name or ""))

	local clickedEvent = Instance.new("BindableEvent")
	local connections = {}
	local destroyed = false
	local clickTarget: GuiButton? = nil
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

	local object = {}
	object.Instance = card
	object.Clicked = clickedEvent.Event
	object.CardId = cardDTO.id
	object.SetSelected = function(_, selected: boolean)
		local stroke = card:FindFirstChildWhichIsA("UIStroke", true)
		if stroke then
			stroke.Thickness = if selected then 3 else 1
			stroke.Color = if selected then Color3.fromRGB(255, 224, 110) else Color3.fromRGB(180, 190, 210)
		end
	end
	object.SetState = function(_, state: string)
		local color = COLORS[state] or COLORS.Normal
		if card:IsA("GuiObject") then
			card.BackgroundColor3 = color
		end
		local stroke = card:FindFirstChildWhichIsA("UIStroke", true)
		if stroke then
			stroke.Color = if state == "Locked" then Color3.fromRGB(255, 224, 110) else color:Lerp(Color3.new(1, 1, 1), 0.35)
		end
		if clickTarget then
			clickTarget.Active = state == "Normal"
			clickTarget.AutoButtonColor = state == "Normal"
		end
	end
	object.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
		for _, connection in ipairs(connections) do
			connection:Disconnect()
		end
		table.clear(connections)
		clickedEvent:Destroy()
		card:Destroy()
	end

	if clickTarget and options and options.clickable == false then
		clickTarget.Active = false
		clickTarget.AutoButtonColor = false
	elseif clickTarget then
		table.insert(connections, clickTarget.Activated:Connect(function()
			if not destroyed then
				clickedEvent:Fire(cardDTO.id)
			end
		end))
	end

	if options and options.selected == true then
		object:SetSelected(true)
	end
	return object
end

return CardView
