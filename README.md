# Guess-The-Rule
GTR (Guess The Rule) — the easy version
GTR is a party puzzle game where you spot a hidden rule and pick a clever card that follows it.

Every round works like this:

You see 4 green cards that follow a secret rule and 3 red cards that don’t.
You guess the rule in your head.
You pick 1 card from a 30-card grid that you think also follows the rule.
Your card locks. Only then do 4 possible rule answers appear.
You pick the rule you think is correct.
The game reveals:
Was your card valid?
Was it common or LEGENDARY?
What was the real rule?
How many points did you get?
Do that 7 times. Highest score wins.

Example:

Green: car, bicycle, skateboard, shopping cart.
Red: book, apple, lamp.
Hidden rule: “Has wheels.”
Obvious pick: bus.
Clever pick: roller skates.
If roller skates is LEGENDARY and you choose “Has wheels”:
VALID +10 / LEGENDARY +50 / RULE +40 = 100 POINTS.
No typing. No speed bonus. No elimination. Just spot the rule, pick a card, watch the reveal.

The whole session is:

Join → tiny practice → lobby → 7 rounds → podium → Play Again

That’s the entire game.

More depth: what actually happens inside one round
Step	Round state	Player perspective	System rules	Time
5A	Example Study	Four green ✓ cards and three red ✗ cards appear. No rule text. You are silently asking, “What do the green ones share?”	The answer grid is still hidden. The server selects a hand-authored rule and puzzle.	6s
5B	Object Pick	A 6×5 grid of 30 image cards appears. You tap one card that you think also follows the rule. You may change it until the timer ends.	Other players’ selections are hidden. Chat/answer indicators are hidden. Early locking gives no bonus.	16s
5C	Object Lock	Your chosen card flips, gets a lock icon, and the rest of the grid dims. Text says “CARD LOCKED.”	The server records cardId. The player cannot change it. Rule options are generated/shown only now.	2s
5D	Rule Pick	Four plausible rule statements appear. You choose the one you believe is the hidden rule. Example: “Found in a kitchen,” “Made mostly of metal,” “Used to prepare food,” “Usually found indoors.”	One option is correct; three are hand-authored decoys. No typing and no appeals.	11s
5E	Validity + Rarity Reveal	Everyone’s cards turn face up. Invalid cards receive a red ✗. Valid cards receive a green ✓ and a rarity label: COMMON / UNCOMMON / RARE / LEGENDARY. Your card stays highlighted. The correct rule is still hidden.	Server validates the card against the rule’s tags. Rarity comes from global pick frequency for that exact puzzle, not from who else happens to be in your server.	5s
5F	Rule Reveal + Score	The exact rule sentence appears: “THE RULE WAS: FOUND IN A KITCHEN.” The correct option turns green. A big score animation adds points, and the cumulative leaderboard reshuffles.	Server awards object, rarity, and rule points separately. Global pick counts update after the reveal.	5s
5G	Transition	“ROUND 2 OF 7.” Optional reaction emotes or a one-line recap: “3 players found LEGENDARY.”	Board clears and the next puzzle loads.	2s
This gives every round three separate clip/reaction beats:

Was my card valid?
How rare was it?
Did I correctly identify the rule?
That is why Rule Hunter has better clip density than a map pin or a single flag reveal.

A complete example round
Suppose Round 3 uses this rule:

THE RULE: FOUND IN A KITCHEN

The example board shows:

✓ frying pan
✓ refrigerator
✓ toaster
✓ spoon
✗ skateboard
✗ pillow
✗ toothbrush
The 30-card answer grid contains roughly 9–10 valid cards:

blender
kettle
oven
plate
microwave
spatula
colander
dishwasher
mortar and pestle
The rest are invalid: guitar, traffic light, crown, tennis ball, sofa, pencil, cloud, camera, horse, umbrella, backpack, ladder, and so on.

You study the examples and decide the rule is probably “found in a kitchen.” You tap mortar and pestle, an unusual but valid card. Your card locks.

Only now do the four rule choices appear:

Found in a kitchen — correct.
Made mostly of metal.
Used to prepare food.
Usually found indoors.
You choose Found in a kitchen.

During 5E, the game reveals all players’ cards. Your mortar-and-pestle gets:

green ✓ — valid;
LEGENDARY — only 2.1% of players chose this card on this puzzle.
During 5F, the rule sentence appears and your correct choice turns green. Your score animation reads:

VALID +10 / LEGENDARY +50 / RULE +40 = 100 POINTS

Meanwhile:

A player who chose microwave gets COMMON +0, valid +10, and correct rule +40 = 50.
A player who chose banana but correctly guessed the rule gets 0 object points and +40 rule points = 40. They still remain engaged.
A player who chose oven but selected “made mostly of metal” gets 10 object points and 0 rule points.
No one is eliminated. Nobody is punished for taking longer. Duplicate picks are allowed and receive the same global rarity. This avoids the private-server collusion problem that a “rarest in this lobby” system would create.

Recommended scoring
Result	Points
Invalid object	0 object points
Valid object	+10
COMMON rarity bonus	+0
UNCOMMON rarity bonus	+10
RARE rarity bonus	+30
LEGENDARY rarity bonus	+50
Correct rule	+40
Speed bonus	0
Maximum round score	100
Rarity should initially use designer-assigned tiers for each puzzle. After you have enough telemetry, switch to global pick share for that exact puzzle. Suggested starting thresholds:

COMMON: 25% or more of historical picks;
UNCOMMON: 10–24.9%;
RARE: 3–9.9%;
LEGENDARY: under 3%.
Tune these after real data; they are starting values, not laws. The key rule is: rarity belongs to the puzzle/card pair, not to the current lobby.

Tiebreakers at the end:

highest total score;
most correct rule guesses;
most LEGENDARY valid cards;
if still tied, shared podium position.
