class_name Guest
extends RefCounted
## One person in the park: a visitor, or somebody who works here (kind says which).

enum { WALK, LINE, BOARD, RIDE, SERVE, SIT, WORK }
# how they are drawn
enum { P_STAND, P_WALK, P_SIT, P_CHEER, P_SICK, P_SWEEP, P_FIX, P_DANCE, P_EAT }
const MAP := 1; const BALLOON := 2; const HAT := 4; const PONCHO := 8; const PLUSH := 16
var i := -1                 # place in the drawing list
var kind := ""
var name := ""
var look := 0               # skin, hair, shirt, trousers and hat, packed into one number
var mode := WALK
var cell := -1              # the path cell this step ends on
var last := -1
var from := Vector3.ZERO    # the step being walked now
var to := Vector3.ZERO
var t0 := 0.0
var dur := 1.0
var pose := P_STAND
var face := 1               # way they walk, and way they stand when they get there
var turn := 1
var due := 0.0              # when to think again
var off := Vector2.ZERO     # everybody keeps to their own bit of path
var pace := 0.85
var ride: Ride = null       # going to it, queueing for it, or on it
var goal := -1
var aim := ""               # what for: ride, food, drink, loo, toy, map, sick, dry, cash, out
var slot := 0               # place in the queue
var qd := 0.0               # distance from the front of the queue
var joined := 0.0
var trail := PackedInt32Array()
# visitors only
var cash := 40.0
var spent := 0.0
var joy := 60.0
var energy := 100.0
var hunger := 20.0
var thirst := 25.0
var loo := 10.0
var sick := 0.0
var brave := 5.0            # how much thrill they like
var tum := 5.0              # how much spinning they can take
var seen := 0.0             # when the numbers above were last brought up to date
var came := 0.0
var stay := 400.0
var think := 0.0
var rode := 0
var done := {}              # ride number -> times
var mind: Array = []        # [what, about, when]
var has := 0
var hold := ""
var hold_till := 0.0
var train := -1

func at(t: float) -> Vector3: return from.lerp(to, clampf((t - t0) / maxf(dur, 0.001), 0.0, 1.0))
func arrived(t: float) -> bool: return t >= t0 + dur - 0.01
func shirt() -> Color: return SHIRTS[(look >> 6) & 31 if ((look >> 6) & 31) < SHIRTS.size() else 0]

const SKINS := [Color("#ffd9b8"), Color("#f0b98c"), Color("#d99a6c"), Color("#b0744a"), Color("#8a5535"), Color("#5f3826"), Color("#ffcfae"), Color("#c98a5e")]
const HAIRS := [Color("#6a4238"), Color("#8a5535"), Color("#b87a40"), Color("#f2c45e"), Color("#d8643e"), Color("#e4e0e8"), Color("#4a4468"), Color("#9a5fb8")]
const SHIRTS := [Color("#e2574f"), Color("#3f86c9"), Color("#f2bc52"), Color("#6cac4c"), Color("#d1568e"), Color("#1f9aa3"), Color("#fff6e2"), Color("#7a4a9c"), Color("#e8a33a"), Color("#a5eedb"), Color("#ffbfd2"), Color("#3d3f6b"), Color("#b0573f"), Color("#c4e07a"), Color("#86b8e8"), Color("#6f7690")]
const LEGS := [Color("#4d5490"), Color("#6a86c0"), Color("#9a6a48"), Color("#6a6a80"), Color("#dcbc8a"), Color("#a9adc4"), Color("#a8434c"), Color("#4a8a70")]
const STAFF_LOOK := { sweeper = [3, 5], mechanic = [1, 0], performer = [4, 6], guard = [11, 3] }
## skin 0-2, hair 3-5, shirt 6-10, legs 11-13, hat 14-16, child 17, long hair 18, bag 19
static func dress(R: RandomNumberGenerator, job := "") -> int:
	var hat := 0 if R.randf() > 0.16 else 1 + R.randi() % 3; var shirt := R.randi() % SHIRTS.size(); var leg := R.randi() % LEGS.size(); var child := 1 if R.randf() < 0.24 else 0
	if job != "": shirt = STAFF_LOOK[job][0]; leg = STAFF_LOOK[job][1]; child = 0; hat = { sweeper = 4, mechanic = 5, performer = 6, guard = 7 }[job]
	return (R.randi() % 8) | ((R.randi() % 8) << 3) | (shirt << 6) | (leg << 11) | (hat << 14) | (child << 17) | ((1 if R.randf() < 0.45 else 0) << 18) | ((1 if R.randf() < 0.2 and job == "" else 0) << 19)

const FIRST := ["Ada", "Alfie", "Amara", "Anouk", "Archie", "Asha", "Beatrix", "Benji", "Bo", "Carmen", "Cleo", "Cosmo", "Dara", "Desmond", "Dot", "Edie", "Eli", "Esme", "Ezra", "Farah", "Felix", "Fern", "Gigi", "Gus", "Hana", "Hugo", "Ida", "Imran", "Iris", "Jamal", "Jun", "Kai", "Kiki", "Lars", "Leila", "Lottie", "Luca", "Mabel", "Malik", "Mei", "Milo", "Nadia", "Nell", "Nico", "Olive", "Omar", "Oscar", "Paloma", "Pip", "Priya", "Quinn", "Rafa", "Ravi", "Rosa", "Rufus", "Sami", "Saoirse", "Silas", "Sunny", "Tariq", "Tess", "Theo", "Tilly", "Uma", "Vera", "Wes", "Winnie", "Xavi", "Yara", "Yusuf", "Zadie", "Zeke"]
const LAST := ["Applewick", "Bagshaw", "Bellweather", "Biscotti", "Bramble", "Brisket", "Butterfield", "Cartwheel", "Clutterbuck", "Cobbler", "Crumpet", "Dabbleton", "Dingle", "Doolally", "Drizzle", "Featherby", "Fiddlewood", "Figg", "Flapjack", "Gumboot", "Hazelnut", "Honeydew", "Huckaback", "Jellicoe", "Juniper", "Kettlewell", "Lark", "Lollygag", "Marmalade", "Merriweather", "Mudge", "Nettle", "Noodleman", "Oatcake", "Okonkwo", "Pancake", "Parsnip", "Peabody", "Pennywhistle", "Pickles", "Plum", "Puddle", "Quill", "Quimby", "Rambleton", "Rhubarb", "Rumblebelly", "Sato", "Shortbread", "Snapdragon", "Sprocket", "Sunday", "Swoop", "Tangle", "Teacake", "Thistle", "Tumble", "Turnip", "Umberto", "Vane", "Waffle", "Whistler", "Wobbleton", "Yonder", "Zephyr", "Zucchini"]
