class_name Fleet
## One permanent collection. One permanent rank per arcade star.
const NAMES := ["BODY", "PAINT", "ENGINE", "SPRINGS", "TIRES", "ROOF", "CREW A", "CREW B"]
const FACES := [4, -1, 2, 3, 1]
const CREW := [
	["NANA", 0, "Grandma / perfect landing +300"],
	["SCOUT", 0, "Dog / barks before a ramp"],
	["JET", 2, "Daredevil / flips from +750"],
	["WREN", 5, "Mechanic / checkpoint repairs"],
	["FOX", 8, "Truth seeker / H for shortcuts"]
]
const PARTS := [
	[
		["LOCAL", 0, "Classic short bus"],
		["RALLY", 3, "Wide arches and a bull bar"],
		["ORBITER", 12, "Aero fins and a glass canopy"]
	],
	[
		["SUNBURST", 0, "School yellow"],
		["LAGOON", 0, "Mint and deep teal"],
		["BERRY", 2, "Raspberry and violet"],
		["FROST", 6, "Ice white and blue"]
	],
	[
		["STANDARD", 0, "Twin orange jets"],
		["ION", 3, "Blue flame / 15% less fuel burn"],
		["NOVA", 10, "Pink flame / 10% more thrust"]
	],
	[
		["STOCK", 0, "Original coilovers"],
		["TOURING", 4, "Damping / softer landings"],
		["STUNT", 9, "Stiffer / more tilt control"]
	],
	[
		["ROAD", 0, "Standard tread"],
		["SPIKES", 4, "Extra traction on ice and mud"],
		["SPORT", 8, "Stronger brakes and acceleration"]
	],
	[
		["LUGGAGE", 0, "Ready for the road"],
		["FIN", 1, "Shark sighting"],
		["UFO", 7, "Definitely a weather balloon"],
		["DUCK", 14, "Oversized bath toy"]
	],
	CREW,
	CREW
]
const COLORS := [Color("#ffbf21"), Color("#26ecc6"), Color("#ff4a94"), Color("#bfeeff")]
const JETS := [Color("#ff712a"), Color("#24dfff"), Color("#ff2995")]
const DEFAULT := [0, 0, 0, 0, 0, 0, 0, 1]


static func unlocked(rank: int) -> int:
	var count := 0
	for i in 7:
		for part in PARTS[i]:
			if part[1] <= rank:
				count += 1
	return count
