local ruleText = "Has wheels"
local options = {
	{ id = "t_opt1", text = "Has wheels" },
	{ id = "t_opt2", text = "Is edible" },
	{ id = "t_opt3", text = "Can fly" },
	{ id = "t_opt4", text = "Lives in water" },
}

local correctOptionId = "t_opt1"
local optionRng = Random.new()
for index = #options, 2, -1 do
	local swapIndex = optionRng:NextInteger(1, index)
	options[index], options[swapIndex] = options[swapIndex], options[index]
end

local guideOptionId: string? = nil
for _, option in ipairs(options) do
	if option.id == correctOptionId and option.text == ruleText then
		guideOptionId = option.id
		break
	end
end

local TutorialData = {
	RuleId = "tutorial_wheels",
	RuleText = ruleText,
	Green = {
		{ id = "t_green_car", name = "Car", icon = "🚗" },
		{ id = "t_green_bicycle", name = "Bicycle", icon = "🚲" },
		{ id = "t_green_skateboard", name = "Skateboard", icon = "🛹" },
		{ id = "t_green_bus", name = "Bus", icon = "🚌" },
	},
	Red = {
		{ id = "t_red_banana", name = "Banana", icon = "🍌" },
		{ id = "t_red_pizza", name = "Pizza", icon = "🍕" },
		{ id = "t_red_tree", name = "Tree", icon = "🌳" },
	},
	Grid = {
		{ id = "t_truck", name = "Truck", icon = "🚚" },
		{ id = "t_taxi", name = "Taxi", icon = "🚕" },
		{ id = "t_police_car", name = "Police Car", icon = "🚓" },
		{ id = "t_motorcycle", name = "Motorcycle", icon = "🏍️" },
		{ id = "t_scooter", name = "Scooter", icon = "🛵" },
		{ id = "t_tractor", name = "Tractor", icon = "🚜" },
		{ id = "t_ambulance", name = "Ambulance", icon = "🚑" },
		{ id = "t_fire_engine", name = "Fire Engine", icon = "🚒" },
		{ id = "t_race_car", name = "Race Car", icon = "🏎️" },
		{ id = "t_wheelchair", name = "Wheelchair", icon = "♿" },
		{ id = "t_roller_skate", name = "Roller Skate", icon = "🛼" },
		{ id = "t_apple", name = "Apple", icon = "🍎" },
		{ id = "t_book", name = "Book", icon = "📘" },
		{ id = "t_cloud", name = "Cloud", icon = "☁️" },
		{ id = "t_cup", name = "Cup", icon = "🥤" },
		{ id = "t_drum", name = "Drum", icon = "🥁" },
		{ id = "t_envelope", name = "Envelope", icon = "✉️" },
		{ id = "t_flower", name = "Flower", icon = "🌷" },
		{ id = "t_guitar", name = "Guitar", icon = "🎸" },
		{ id = "t_hat", name = "Hat", icon = "🎩" },
		{ id = "t_ice_cream", name = "Ice Cream", icon = "🍦" },
		{ id = "t_jar", name = "Jar", icon = "🫙" },
		{ id = "t_key", name = "Key", icon = "🔑" },
		{ id = "t_lamp", name = "Lamp", icon = "💡" },
		{ id = "t_moon", name = "Moon", icon = "🌙" },
		{ id = "t_notebook", name = "Notebook", icon = "📓" },
		{ id = "t_orange", name = "Orange", icon = "🍊" },
		{ id = "t_pillow", name = "Pillow", icon = "🛏️" },
		{ id = "t_quilt", name = "Quilt", icon = "🧶" },
		{ id = "t_rainbow", name = "Rainbow", icon = "🌈" },
	},
	Options = options,
	CorrectOptionId = correctOptionId,
	GuideCardId = "t_truck",
	GuideOptionId = guideOptionId,
	RarityByCardId = {
		t_truck = "COMMON",
		t_taxi = "COMMON",
		t_police_car = "COMMON",
		t_motorcycle = "COMMON",
		t_scooter = "UNCOMMON",
		t_tractor = "UNCOMMON",
		t_ambulance = "UNCOMMON",
		t_fire_engine = "RARE",
		t_race_car = "RARE",
		t_wheelchair = "RARE",
		t_roller_skate = "LEGENDARY",
	},
	BotResults = {
		{ id = "T_B1", gridCardId = "t_truck", valid = true, rarity = "COMMON", ruleCorrect = true },
		{ id = "T_B2", gridCardId = "t_book", valid = false, rarity = "NONE", ruleCorrect = true },
		{ id = "T_B3", gridCardId = "t_wheelchair", valid = true, rarity = "RARE", ruleCorrect = false },
		{ id = "T_B4", gridCardId = "t_scooter", valid = true, rarity = "UNCOMMON", ruleCorrect = true },
	},
	Coach = {
		Next = "NEXT",
		Finish = "FINISH",
		Skip = "SKIP TUTORIAL",
		Steps = {
			{
				id = "Welcome",
				text = "Welcome to {game}! We will play a private match and uncover a hidden rule. It takes about a minute.",
				spot = { targets = {}, dim = true, block = false, interactive = true },
				advance = "next",
				buttonText = "LET'S GO",
			},
			{
				id = "Green",
				text = "These GREEN cards all <b>FOLLOW</b> the secret rule.",
				spot = { targets = { "GreenPanel" }, dim = true, block = false, interactive = false },
				advance = "next",
			},
			{
				id = "Red",
				text = "These RED cards do <b>NOT</b> follow the secret rule.",
				spot = { targets = { "RedPanel" }, dim = true, block = false, interactive = false },
				advance = "next",
			},
			{
				id = "Pattern",
				text = "Find what the green cards share that the red ones don't: Car, Bicycle, Skateboard and Bus all have <b>wheels</b>. Banana, Pizza and Tree don't. So the secret rule is probably about wheels.",
				spot = { targets = { "ExamplesPanel" }, dim = true, block = false, interactive = false },
				advance = "next",
			},
			{
				id = "Pick",
				text = "Now pick a grid card that follows the same rule. The <b>Truck</b> has wheels just like the green cards, so it fits. Tap it!",
				spot = { targets = { "@GuideCard" }, dim = true, block = true, interactive = true },
				advance = "event",
				event = "CardFocused",
			},
			{
				id = "Review",
				text = "You can pick another card with RETURN, or press NEXT to keep this one. Once you press LOCK IN, there is no way back.",
				spot = { targets = { "ReturnButton" }, dim = true, block = false, interactive = true },
				advance = "next",
			},
			{
				id = "Lock",
				text = "Happy with it? Press <b>LOCK IN</b> to commit your card.",
				spot = { targets = { "LockInButton" }, dim = true, block = true, interactive = true },
				advance = "event",
				event = "LockSent",
			},
			{
				id = "Rule",
				text = "Now choose the rule. Every green card has wheels, so the answer is <b>Has wheels</b>.",
				spot = { targets = { "@GuideOption" }, dim = true, block = true, interactive = true },
				advance = "event",
				event = "RuleSent",
				confetti = true,
			},
			{
				id = "Reveal",
				text = "Your card was {validResult} ({rarity}); your rule choice was {ruleResult}.",
				spot = { targets = { "BadgeRow" }, dim = true, block = false, interactive = false },
				advance = "next",
			},
			{
				id = "Points",
				text = "Points: {valid} for a correct card, COMMON +0 / UNCOMMON +{uncommon} / RARE +{rare} / LEGENDARY +{legendary}, and +{rule} for the right rule.",
				spot = { targets = { "PointsLabel" }, dim = true, block = false, interactive = false },
				advance = "next",
			},
			{
				id = "Grow",
				text = "A taller pillar means more points. Watch the standings grow!",
				spot = { targets = {}, Dim = 1, Block = false },
				advance = "next",
			},
			{
				id = "Finish",
				text = "The real game has 7 rounds. Play with friends on a PvP pad or with bots on a Bot pad.",
				advance = "next",
				buttonText = "FINISH",
			},
		},
	},
}

return TutorialData
