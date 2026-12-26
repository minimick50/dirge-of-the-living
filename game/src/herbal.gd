class_name Herbal
## What grows, which way it pulls, and what is waiting at the bottom of the pot.

# land, name, which prop, how big, how far it pulls (quicker is right, hotter is up), what sort of road it takes, and what Annet Gall has to say about it
const HERBS := {
	"heather": {"r": 0, "n": "Moor Heather", "p": "heather", "s": 1.5, "v": [.17, .03], "k": "s", "d": "Harmless. It will always do what it is told, and it will never do any more."},
	"tallow": {"r": 0, "n": "Candle Ends", "p": "votives", "s": 1.1, "v": [-.02, .20], "k": "z", "d": "Off the graves. Somebody lit those for somebody. That is what does it. It is not the wax."},
	"moss": {"r": 0, "n": "Widow's Caps", "p": "mushrooms", "s": 1.6, "v": [-.19, -.05], "k": "l", "d": "They come up where people have stood about. Slow. Very slow. You could go and have a sit down."},
	"poppy": {"r": 1, "n": "Field Poppy", "p": "poppies", "s": 1.3, "v": [-.09, -.19], "k": "r", "d": "Everybody knows about poppies. Everybody is wrong. It is the seeds."},
	"sunflower": {"r": 1, "n": "Sunflower", "p": "sunflowers", "s": .8, "v": [.12, .25], "k": "l", "d": "Cheerful. I never trusted them. They follow you round the garden."},
	"gourd": {"r": 1, "n": "Lantern Gourd", "p": "pumpkins", "s": .7, "v": [-.24, .13], "k": "o", "d": "Take the face off first. It puts people off."},
	"foxfire": {"r": 2, "n": "Foxfire", "p": "foxfire", "s": 1.2, "v": [.25, -.10], "k": "z", "d": "It is only rotten wood that has had an idea."},
	"toadstool": {"r": 2, "n": "Red Toadstool", "p": "toadstools", "s": 1.6, "v": [-.27, .07], "k": "r", "d": "One of these and you will see your grandmother. Two, and she will see you."},
	"fern": {"r": 2, "n": "Coffin Fern", "p": "fern", "s": 1.4, "v": [-.03, -.24], "k": "s", "d": "Straight down, like a stone in a well. It is the only honest thing in that wood."},
	"iceflower": {"r": 3, "n": "Iceflower", "p": "iceflower", "s": 1.5, "v": [.05, -.34], "k": "l", "d": "Hold it by the stalk. No, you would not feel it, would you?"},
	"rime": {"r": 3, "n": "Singing Rime", "p": "crystals", "s": .42, "v": [-.32, -.12], "k": "s", "d": "Put it by your ear. I would, if somebody would pick me up."},
	"thrift": {"r": 3, "n": "Snow Thrift", "p": "thrift", "s": 1.6, "v": [.22, -.21], "k": "o", "d": "It grows on nothing, out of spite. I have known people like that. They live for ever."},
	"rose": {"r": 4, "n": "Cathedral Rose", "p": "roses", "s": .9, "v": [.19, .29], "k": "r", "d": "They watered those with something. I would not like to say what. It has worked, though."},
	"lavender": {"r": 4, "n": "Lavender", "p": "lavender", "s": 1.4, "v": [-.21, -.25], "k": "z", "d": "For sleeping. And for moths. It cannot tell the difference, and I have stopped explaining."},
	"lily": {"r": 4, "n": "King's Lily", "p": "lilies", "s": 1.3, "v": [-.30, .20], "k": "l", "d": "They put them on kings. The kings do not notice. The pot will."},
	"glass": {"r": 5, "n": "Fire-Glass", "p": "obsidian", "s": .36, "v": [.06, .41], "k": "s", "d": "That is not a plant. It has never let that stop it."},
	"thistle": {"r": 5, "n": "Iron Thistle", "p": "ironthistle", "s": 1.3, "v": [.37, .06], "k": "z", "d": "It comes up where swords have been left. It will take the skin off the pot, so be quick."},
	"briar": {"r": 5, "n": "Burnt Briar", "p": "briars", "s": .5, "v": [-.12, .36], "k": "o", "d": "It has been on fire for forty years, and it is still in flower. I should like that on my stone."}}

const FORM := ["Water", "Oil", "Blood"]; const VERB := ["to drink", "to throw", "for the dead"]
# what there is to find: where it lies, what colour it is, and what it does drunk, thrown and poured
const MAKES := {
	"mend": {"n": "Mending", "at": [.31, .17], "c": Color(.45, .95, .5), "d": ["You mend, at once and then for a while.", "Heals your dead wherever it breaks, and goes on doing it.", "Your dead knit themselves together as they fight."]},
	"fury": {"n": "Fury", "at": [.18, .60], "c": Color(1.0, .28, .16), "d": ["Everything that you do hurts more.", "The living forget who they were angry with, and hit whoever is nearest.", "Your dead hit very much harder."]},
	"stone": {"n": "Stone", "at": [-.48, .20], "c": Color(.68, .7, .74), "d": ["Blows land on you as if you were a wall.", "The living stop where they are, and go grey.", "Your dead shrug off a third of whatever hits them."]},
	"quick": {"n": "Quickening", "at": [.70, .16], "c": Color(.4, .85, 1.0), "d": ["You are faster, and your spells come back sooner.", "It is very slippery. The living go everywhere at once.", "Your dead run."]},
	"shade": {"n": "Shade", "at": [-.30, -.40], "c": Color(.42, .4, .66), "d": ["Nobody can see you.", "A dark place. Nobody can see you while you stand in it.", "One blow in three goes straight through your dead."]},
	"rot": {"n": "Rot", "at": [-.68, -.18], "c": Color(.66, .86, .2), "d": ["Whoever comes near you begins to cough.", "A cloud that makes the living ill.", "Whatever your dead bite, sickens."]},
	"fire": {"n": "Fire", "at": [-.16, .80], "c": Color(1.0, .55, .14), "d": ["You are too hot to stand next to.", "It burns, and it goes on burning.", "Your dead set light to what they hit."]},
	"frost": {"n": "Frost", "at": [.14, -.74], "c": Color(.72, .92, 1.0), "d": ["The living slow down and stop, as they come near.", "Freezes everybody it reaches to the ground.", "Your dead are so cold that it hurts to be hit."]},
	"wake": {"n": "Waking", "at": [.62, -.50], "c": Color(1.0, .42, .72), "d": ["Your essence fills, and for a little while spells cost nothing.", "Every corpse that it touches gets up and fights for you.", "Your dead remember something. They are all a little further on than they were."]},
	"truth": {"n": "Truth", "at": [-.66, .56], "c": Color(.98, .92, .7), "d": ["You can see everything that is hidden, a long way off.", "They see what is standing in front of them, and they run.", "Your dead know exactly where it hurts."]},
	"sleep": {"n": "The Long Sleep", "at": [-.62, -.62], "c": Color(.52, .3, .85), "d": ["You lie down and are dead for a moment. Then you get up, whole.", "The living lie down where they are, and dream.", "It wakes the ones that you have lately lost. They come back."]},
	"soup": {"n": "Soup", "at": [9, 9], "c": Color(.72, .5, .26), "d": ["It is soup. It does you a little good.", "It is hot soup.", "They look at it. One of them says thank you."]}}
const SCUM := [[.10, .37, .09], [-.24, .32, .10], [.50, .02, .08], [-.12, -.24, .08], [.40, -.27, .10], [-.48, -.02, .08], [.42, .42, .11], [-.44, .46, .09], [.02, -.50, .09], [-.44, -.52, .08], [.0, .62, .07], [.84, -.18, .12], [-.86, .24, .10], [.36, -.66, .09]]
const NEAR := [.16, .10, .05]  # one star, two, three
const FULL := 6; const GRID := 32
const WELL := {"mend": "They will all sleep well tonight, and think well of everybody.", "shade": "Nobody will be able to say, afterwards, who was there.", "truth": "They will not be able to help themselves.", "quick": "They are going to dance until it is light.", "sleep": "The watch have the first cup of the day. They always do."}
static func road(k: String, ground: bool, n := 26) -> PackedVector2Array:
	## the way that it goes, from wherever you are
	var H: Dictionary = HERBS[k]; var d := Vector2(H.v[0], H.v[1]) * (1.5 if ground else 1.0); var m := Vector2(-d.y, d.x); var o := PackedVector2Array()
	for i in range(1, n + 1):
		var u := float(i) / n; var a := u; var b := 0.0
		match H.k:
			"l": b = .42 * sin(PI * u)
			"r": b = -.42 * sin(PI * u)
			"z": b = .17 * sin(4 * PI * u)
			"o": a = u + .26 * sin(TAU * u); b = .26 * (1.0 - cos(TAU * u))
		o.append(d * a + m * b)
	return o
