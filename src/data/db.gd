class_name DB
## All static game content. Tuning lives here so balance changes never touch logic.

const PX_PER_POINT := 100.0

# --- Biomes ----------------------------------------------------------------
# plats: weight per platform kind. enemies: [kind, weight]. rate: seconds between spawns.
const BIOMES: Array[Dictionary] = [
	{"id": "brick", "name": "Brick Well", "from": 0, "tip": "Your gun trails behind you. Move to aim it.",
		"tint": Color("d9695a"), "dark": Color("3a1618"), "plats": {"normal": 90, "spring": 6},
		"enemies": [["crawler", 1]], "rate": 6.5, "boss": ""},
	{"id": "nest", "name": "Crawler Nest", "from": 50, "tip": "Cracked planks give way.",
		"tint": Color("e0a03c"), "dark": Color("33200c"), "plats": {"normal": 55, "crumble": 38, "spring": 6},
		"enemies": [["crawler", 5], ["spider", 3]], "rate": 4.6, "boss": "king"},
	{"id": "fungus", "name": "Fungal Hollow", "from": 110, "tip": "Mossy caps launch you high.",
		"tint": Color("63c96a"), "dark": Color("0f2a1a"), "plats": {"normal": 58, "shroom": 24, "crumble": 14},
		"enemies": [["spitter", 4], ["frog", 3], ["crawler", 2]], "rate": 4.2, "boss": "fungus"},
	{"id": "ice", "name": "Frozen Shaft", "from": 180, "tip": "Ice slides. Plan your landings.",
		"tint": Color("7cc4f0"), "dark": Color("12243a"), "plats": {"ice": 75, "crumble": 15, "spring": 8},
		"enemies": [["bat", 4], ["hedgehog", 4], ["thwomp", 2]], "rate": 3.9, "boss": "yeti"},
	{"id": "clock", "name": "Clockwork", "from": 260, "tip": "Brass ledges bounce bullets.",
		"tint": Color("d9a441"), "dark": Color("122a2c"), "plats": {"metal": 48, "moving": 40, "spring": 8},
		"enemies": [["saw", 3], ["turret", 4], ["bat", 2]], "rate": 3.8, "boss": "clockeye"},
	{"id": "lava", "name": "Molten Throat", "from": 350, "tip": "The lava is rising. Keep climbing!",
		"tint": Color("ff7a3c"), "dark": Color("2a0f0b"), "plats": {"normal": 52, "crumble": 28, "moving": 14, "spring": 6},
		"enemies": [["slug", 4], ["bomb", 4], ["hedgehog", 2], ["crawler", 2]], "rate": 3.5, "boss": "skull"},
	{"id": "void", "name": "The Void", "from": 450, "tip": "Low gravity. Ledges flicker.",
		"tint": Color("a184ff"), "dark": Color("120d30"), "plats": {"normal": 48, "blink": 34, "moving": 14, "spring": 4},
		"enemies": [["ghost", 4], ["eye", 4], ["jelly", 3]], "rate": 3.4, "boss": "squid"},
]
const LOOP_FROM := 560     # beyond this, every LOOP_LEN points is a remixed biome
const LOOP_LEN := 80
const PLAT_ART := {"brick": "brick", "nest": "plank", "fungus": "moss", "ice": "ice", "clock": "metal", "lava": "basalt", "void": "crystal"}

const BOSSES := {
	"king": {"name": "CRAWLER KING", "hp": 6}, "fungus": {"name": "MOTHER SPORE", "hp": 7},
	"yeti": {"name": "OLD FROSTJAW", "hp": 8}, "clockeye": {"name": "THE OVERSEER", "hp": 9},
	"skull": {"name": "CINDERSKULL", "hp": 10}, "squid": {"name": "THE LAST EYE", "hp": 12},
}

# Points and coins per enemy kill.
const ENEMIES := {
	"crawler": {"pts": 2, "coins": 1}, "spider": {"pts": 2, "coins": 1}, "spitter": {"pts": 3, "coins": 2},
	"frog": {"pts": 3, "coins": 2}, "bat": {"pts": 3, "coins": 2}, "hedgehog": {"pts": 3, "coins": 2},
	"thwomp": {"pts": 3, "coins": 2}, "saw": {"pts": 0, "coins": 0}, "turret": {"pts": 4, "coins": 2},
	"slug": {"pts": 3, "coins": 2}, "bomb": {"pts": 3, "coins": 2}, "ghost": {"pts": 4, "coins": 3},
	"eye": {"pts": 4, "coins": 3}, "jelly": {"pts": 4, "coins": 3},
}

# --- Mid-run events ---------------------------------------------------------
const EVENTS := {
	"coinrain": {"name": "COIN RAIN", "time": 9.0, "good": true},
	"overdrive": {"name": "OVERDRIVE", "sub": "Fast trigger, double points", "time": 9.0, "good": false},
	"jam": {"name": "GUN JAM", "sub": "Climb while you can", "time": 9.0, "good": true},
	"rush": {"name": "CRAWLER RUSH", "time": 9.0, "good": false},
	"blackout": {"name": "BLACKOUT", "time": 11.0, "good": false},
	"wind": {"name": "CROSSWIND", "time": 10.0, "good": false},
	"moon": {"name": "MOON JUMP", "sub": "Gravity takes a break", "time": 10.0, "good": true},
	"quake": {"name": "EARTHQUAKE", "sub": "Every ledge crumbles", "time": 9.0, "good": false},
}

# --- Characters -------------------------------------------------------------
# unlock: {"coins": n} buyable, {"level": n} automatic, {"ach": id} automatic, {} owned at start
const CHARACTERS: Array[Dictionary] = [
	{"id": "pip", "name": "Pip", "desc": "Just a blob with a problem.", "foot": Color("ffb800"), "unlock": {}},
	{"id": "ribbert", "name": "Ribbert", "desc": "Jumps 10% higher.", "foot": Color("37d67a"), "unlock": {"coins": 400}},
	{"id": "mope", "name": "Mope", "desc": "Enemies move 10% slower.", "foot": Color("8f7bff"), "unlock": {"level": 4}},
	{"id": "tango", "name": "Tango", "desc": "Runs 12% faster.", "foot": Color("ff8a2a"), "unlock": {"coins": 900}},
	{"id": "wraps", "name": "Wraps", "desc": "Starts every run with a shield.", "foot": Color("e9dfc8"), "unlock": {"coins": 1500}},
	{"id": "scorch", "name": "Scorch", "desc": "Kills score +1.", "foot": Color("ff4b55"), "unlock": {"ach": "kills_100"}},
	{"id": "bolt", "name": "Bolt", "desc": "Trigger is 12% slower.", "foot": Color("4aa3ff"), "unlock": {"level": 9}},
	{"id": "crumbs", "name": "Crumbs", "desc": "Hold jump to glide.", "foot": Color("b9783f"), "unlock": {"coins": 2200}},
	{"id": "lottie", "name": "Lottie", "desc": "Regrows a shield every 90 points.", "foot": Color("ff8fc0"), "unlock": {"level": 14}},
	{"id": "shade", "name": "Shade", "desc": "Close calls pay double.", "foot": Color("2c2c34"), "unlock": {"ach": "close_250"}},
	{"id": "boulder", "name": "Boulder", "desc": "Stomps enemies flat.", "foot": Color("9a9a9a"), "unlock": {"coins": 3500}},
	{"id": "boo", "name": "Boo", "desc": "Bullets are harmless until they bounce.", "foot": Color("bfe8ff"), "unlock": {"level": 20}},
	{"id": "rattles", "name": "Rattles", "desc": "Can double jump.", "foot": Color("f2ecdc"), "unlock": {"coins": 5000}},
	{"id": "stitch", "name": "Stitch", "desc": "Gets back up once per run.", "foot": Color("7fae5a"), "unlock": {"ach": "boss_10"}},
	{"id": "midas", "name": "Midas", "desc": "Coins are worth 30% more.", "foot": Color("ffd23c"), "unlock": {"coins": 8000}},
	{"id": "nova", "name": "Nova", "desc": "Picks from four perks, not three.", "foot": Color("4657d8"), "unlock": {"ach": "score_560"}},
]

# --- Guns -------------------------------------------------------------------
# rate: multiplies seconds between shots (higher = calmer). bounces: relative to base.
const GUNS: Array[Dictionary] = [
	{"id": "blaster", "name": "Blaster", "desc": "Reliable. Mostly for hitting you.", "rate": 1.0, "speed": 620, "bounces": 0, "unlock": {}},
	{"id": "revolver", "name": "Big Iron", "desc": "Slow, fast and pierces enemies.", "rate": 1.35, "speed": 820, "bounces": 0, "pierce": 9, "recoil": 1.3, "unlock": {"coins": 350}},
	{"id": "shotgun", "name": "Double Trouble", "desc": "Three pellets that fizzle quickly.", "rate": 1.3, "speed": 600, "bounces": -3, "count": 3, "spread": 0.2, "recoil": 1.6, "unlock": {"level": 3}},
	{"id": "ball", "name": "Rubber Launcher", "desc": "Bounces forever. Bonus point per kill.", "rate": 1.15, "speed": 520, "bounces": 6, "size": 1.5, "bonus": 1, "unlock": {"coins": 800}},
	{"id": "crossbow", "name": "Ledge Bow", "desc": "Bolts stick in walls. Stand on them.", "rate": 1.2, "speed": 760, "special": "stick", "bounces": -99, "unlock": {"level": 6}},
	{"id": "bubble", "name": "Bubbler", "desc": "Big, slow, easy to read.", "rate": 1.0, "speed": 260, "bounces": -1, "size": 2.0, "unlock": {"coins": 1200}},
	{"id": "boomerang", "name": "Returner", "desc": "Comes back. Catch it for a point.", "rate": 1.25, "speed": 640, "special": "return", "bounces": -99, "size": 1.5, "unlock": {"coins": 1800}},
	{"id": "rail", "name": "Rail Gun", "desc": "Pierces everything, never bounces.", "rate": 1.9, "speed": 1500, "special": "rail", "bounces": -99, "pierce": 99, "recoil": 2.0, "unlock": {"level": 12}},
	{"id": "freeze", "name": "Cold Snap", "desc": "Hits chill every enemy on screen.", "rate": 1.15, "speed": 600, "bounces": 0, "special": "freeze", "unlock": {"coins": 2600}},
	{"id": "flame", "name": "Hot Breath", "desc": "Short puffs of fire. No ricochets.", "rate": 0.55, "speed": 420, "bounces": -99, "life": 0.55, "size": 1.8, "special": "flame", "recoil": 0.35, "unlock": {"ach": "biome_lava"}},
	{"id": "zapper", "name": "Wobble Zapper", "desc": "Shots weave as they fly.", "rate": 1.0, "speed": 560, "bounces": 1, "special": "wave", "bonus": 1, "unlock": {"level": 17}},
	{"id": "golden", "name": "Golden Gun", "desc": "Kills drop double coins.", "rate": 1.1, "speed": 700, "bounces": 0, "special": "gold", "unlock": {"coins": 6000}},
	{"id": "rocket", "name": "Bad Idea", "desc": "Explodes on the first wall. +2 per kill.", "rate": 1.7, "speed": 480, "bounces": -99, "size": 1.6, "special": "rocket", "bonus": 2, "recoil": 2.2, "unlock": {"level": 23}},
	{"id": "party", "name": "Party Popper", "desc": "Every shot is a surprise.", "rate": 1.1, "speed": 600, "bounces": 0, "special": "party", "unlock": {"ach": "runs_100"}},
	{"id": "minigun", "name": "No Thank You", "desc": "Double fire rate. +1 per kill.", "rate": 0.5, "speed": 640, "bounces": -2, "size": 0.8, "recoil": 0.45, "bonus": 1, "unlock": {"coins": 9000}},
	{"id": "cosmic", "name": "Event Horizon", "desc": "Shots leave one wall, enter the other.", "rate": 1.1, "speed": 560, "bounces": 0, "special": "wrap", "bonus": 1, "unlock": {"ach": "boss_all"}},
]

const HATS: Array[Dictionary] = [
	{"id": "none", "name": "Bare Blob", "unlock": {}},
	{"id": "party", "name": "Party Cone", "unlock": {"level": 2}},
	{"id": "cone", "name": "Traffic Cone", "unlock": {"coins": 150}},
	{"id": "bucket", "name": "Bucket", "unlock": {"coins": 250}},
	{"id": "hardhat", "name": "Hard Hat", "unlock": {"ach": "runs_10"}},
	{"id": "cowboy", "name": "Ten Gallon", "unlock": {"coins": 500}},
	{"id": "propeller", "name": "Propeller", "unlock": {"level": 7}},
	{"id": "chef", "name": "Chef", "unlock": {"coins": 700}},
	{"id": "headphones", "name": "Headphones", "unlock": {"coins": 1000}},
	{"id": "mushroom", "name": "Mushroom", "unlock": {"ach": "biome_fungus"}},
	{"id": "army", "name": "Helmet", "unlock": {"level": 11}},
	{"id": "pirate", "name": "Pirate", "unlock": {"coins": 1600}},
	{"id": "viking", "name": "Viking", "unlock": {"ach": "biome_ice"}},
	{"id": "tophat", "name": "Top Hat", "unlock": {"coins": 2800}},
	{"id": "wizard", "name": "Wizard", "unlock": {"level": 18}},
	{"id": "halo", "name": "Halo", "unlock": {"ach": "close_1000"}},
	{"id": "crown", "name": "Crown", "unlock": {"ach": "biome_void"}},
]

const TRAILS: Array[Dictionary] = [
	{"id": "none", "name": "No Trail", "colors": [], "unlock": {}},
	{"id": "chalk", "name": "Chalk", "colors": ["ffffff", "d8d8d8"], "unlock": {"coins": 200}},
	{"id": "ember", "name": "Ember", "colors": ["ff5a2a", "ffc23c"], "unlock": {"level": 5}},
	{"id": "mint", "name": "Mint", "colors": ["5af2b0", "c8ffe6"], "unlock": {"coins": 600}},
	{"id": "bubblegum", "name": "Bubblegum", "colors": ["ff7ac0", "ffd0ea"], "unlock": {"coins": 1100}},
	{"id": "toxic", "name": "Toxic", "colors": ["a8ff2a", "3ca83c"], "unlock": {"level": 10}},
	{"id": "frost", "name": "Frost", "colors": ["8fe0ff", "ffffff"], "unlock": {"ach": "biome_ice"}},
	{"id": "royal", "name": "Royal", "colors": ["8a5cff", "ffd23c"], "unlock": {"coins": 2400}},
	{"id": "rainbow", "name": "Rainbow", "colors": ["ff4b55", "ffb800", "5af27a", "4aa3ff", "b07aff"], "unlock": {"level": 25}},
	{"id": "void", "name": "Voidlight", "colors": ["3a1f8f", "ff5af2", "ffffff"], "unlock": {"ach": "boss_all"}},
]

# --- Permanent upgrades: cost per level -------------------------------------
const UPGRADES: Array[Dictionary] = [
	{"id": "magnet", "name": "Pocket Magnet", "icon": "pickups/magnet", "desc": "Coins fly to you from further away.", "costs": [100, 250, 600, 1400, 3000]},
	{"id": "power", "name": "Long Fuse", "icon": "pickups/hourglass", "desc": "Power-ups last 10% longer.", "costs": [150, 350, 800, 1800, 4000]},
	{"id": "coin", "name": "Fat Wallet", "icon": "pickups/coin", "desc": "Coins are worth 8% more.", "costs": [200, 500, 1100, 2500, 5000]},
	{"id": "luck", "name": "Loaded Dice", "icon": "perks/clover", "desc": "Power-ups appear more often.", "costs": [200, 450, 1000, 2200, 4500]},
	{"id": "reroll", "name": "Second Opinion", "icon": "ui/retry", "desc": "One more free perk reroll per run.", "costs": [400, 1500, 4500]},
	{"id": "start", "name": "Head Start", "icon": "pickups/jetpack", "desc": "Launch 8 points higher.", "costs": [300, 700, 1500, 3200, 6500]},
	{"id": "nerve", "name": "Steady Nerves", "icon": "perks/eye", "desc": "Combos last 0.5s longer.", "costs": [150, 400, 900, 2000, 4200]},
	{"id": "study", "name": "Quick Study", "icon": "pickups/star", "desc": "Earn 6% more XP.", "costs": [250, 600, 1300, 2800, 5500]},
]

# --- Perks (picked during a run) --------------------------------------------
const PERKS: Array[Dictionary] = [
	{"id": "boots", "name": "Winged Boots", "desc": "Run faster and jump higher.", "max": 3},
	{"id": "vest", "name": "Steel Vest", "desc": "Gain a shield now. Hold one more.", "max": 3},
	{"id": "spring", "name": "Spare Spring", "desc": "One extra jump in mid-air.", "max": 2},
	{"id": "phase", "name": "Phase Rounds", "desc": "New bullets stay harmless for longer.", "max": 2},
	{"id": "blast", "name": "Powder Keg", "desc": "Kills explode and hit nearby enemies.", "max": 1},
	{"id": "clover", "name": "Lucky Clover", "desc": "More coins and power-ups.", "max": 3},
	{"id": "fangs", "name": "Bullet Vampire", "desc": "Every 8 kills restores a shield.", "max": 1},
	{"id": "snail", "name": "Heavy Trigger", "desc": "Your gun fires 15% slower.", "max": 3},
	{"id": "parachute", "name": "Parachute", "desc": "Survive one fall out of the well.", "max": 2},
	{"id": "twin", "name": "Twin Barrel", "desc": "+1 bullet per shot. Kills score +2.", "max": 1},
	{"id": "eye", "name": "Deadeye", "desc": "Bullets bend towards enemies.", "max": 2},
	{"id": "snow", "name": "Frostbite", "desc": "Enemies are 15% slower.", "max": 3},
	{"id": "bounty", "name": "Bounty Board", "desc": "+2 coins per kill.", "max": 3},
	{"id": "anvil", "name": "Anvil Boots", "desc": "Stomp enemies to defeat them.", "max": 1},
	{"id": "adrenaline", "name": "Adrenaline", "desc": "Close calls score +1 and slow time.", "max": 2},
	{"id": "ricochet", "name": "Trick Shooter", "desc": "+1 point per bounce before a kill.", "max": 2},
]

const POWERUPS := {
	"shield": {"name": "Shield", "w": 24}, "magnet": {"name": "Magnet", "w": 16, "time": 9.0},
	"hourglass": {"name": "Slow Motion", "w": 14, "time": 5.0}, "ghostbullet": {"name": "Bulletproof", "w": 16, "time": 7.0},
	"jetpack": {"name": "Jetpack", "w": 12, "time": 2.0}, "star": {"name": "Double Points", "w": 14, "time": 10.0},
	"chest": {"name": "Treasure", "w": 10},
}

# --- Achievements: stat >= goal ----------------------------------------------
const ACHIEVEMENTS: Array[Dictionary] = [
	{"id": "score_25", "name": "Getting a Grip", "stat": "best", "goal": 25, "coins": 50},
	{"id": "score_50", "name": "Out of the Bricks", "stat": "best", "goal": 50, "coins": 100},
	{"id": "score_100", "name": "Triple Digits", "stat": "best", "goal": 100, "coins": 200},
	{"id": "score_200", "name": "Well Travelled", "stat": "best", "goal": 200, "coins": 400},
	{"id": "score_350", "name": "Heat Seeker", "stat": "best", "goal": 350, "coins": 700},
	{"id": "score_560", "name": "Beyond the Void", "stat": "best", "goal": 560, "coins": 1500},
	{"id": "score_1000", "name": "Bottomless", "stat": "best", "goal": 1000, "coins": 4000},
	{"id": "biome_fungus", "name": "Fun Guy", "stat": "biome", "goal": 2, "coins": 100},
	{"id": "biome_ice", "name": "Cold Feet", "stat": "biome", "goal": 3, "coins": 200},
	{"id": "biome_clock", "name": "Like Clockwork", "stat": "biome", "goal": 4, "coins": 300},
	{"id": "biome_lava", "name": "Heartburn", "stat": "biome", "goal": 5, "coins": 500},
	{"id": "biome_void", "name": "Stare Back", "stat": "biome", "goal": 6, "coins": 800},
	{"id": "kills_10", "name": "Pest Control", "stat": "kills", "goal": 10, "coins": 50},
	{"id": "kills_100", "name": "Exterminator", "stat": "kills", "goal": 100, "coins": 250},
	{"id": "kills_500", "name": "Accidental Hero", "stat": "kills", "goal": 500, "coins": 800},
	{"id": "kills_2500", "name": "Ecosystem Collapse", "stat": "kills", "goal": 2500, "coins": 3000},
	{"id": "close_25", "name": "That Was Close", "stat": "close", "goal": 25, "coins": 75},
	{"id": "close_250", "name": "Bullet Whisperer", "stat": "close", "goal": 250, "coins": 400},
	{"id": "close_1000", "name": "Untouchable", "stat": "close", "goal": 1000, "coins": 1500},
	{"id": "trick_10", "name": "Off the Wall", "stat": "trick", "goal": 10, "coins": 100},
	{"id": "trick_100", "name": "Geometry Teacher", "stat": "trick", "goal": 100, "coins": 500},
	{"id": "trick_500", "name": "Pool Shark", "stat": "trick", "goal": 500, "coins": 1500},
	{"id": "boss_1", "name": "Regicide", "stat": "bosses", "goal": 1, "coins": 200},
	{"id": "boss_10", "name": "Boss Fight Club", "stat": "bosses", "goal": 10, "coins": 1000},
	{"id": "boss_all", "name": "Full House", "stat": "boss_kinds", "goal": 6, "coins": 2500},
	{"id": "coins_500", "name": "Loose Change", "stat": "coins", "goal": 500, "coins": 100},
	{"id": "coins_5000", "name": "Wishing Well", "stat": "coins", "goal": 5000, "coins": 600},
	{"id": "coins_25000", "name": "Drained the Well", "stat": "coins", "goal": 25000, "coins": 2500},
	{"id": "runs_10", "name": "Try, Try Again", "stat": "runs", "goal": 10, "coins": 50},
	{"id": "runs_100", "name": "Frequent Faller", "stat": "runs", "goal": 100, "coins": 500},
	{"id": "runs_500", "name": "It's a Lifestyle", "stat": "runs", "goal": 500, "coins": 2500},
	{"id": "power_50", "name": "Powered Up", "stat": "powerups", "goal": 50, "coins": 200},
	{"id": "power_500", "name": "Overpowered", "stat": "powerups", "goal": 500, "coins": 1200},
	{"id": "combo_5", "name": "On a Roll", "stat": "combo", "goal": 5, "coins": 150},
	{"id": "combo_15", "name": "Unstoppable", "stat": "combo", "goal": 15, "coins": 900},
	{"id": "daily_7", "name": "Regular", "stat": "dailies", "goal": 7, "coins": 700},
	{"id": "missions_10", "name": "Errand Blob", "stat": "missions", "goal": 10, "coins": 300},
	{"id": "missions_100", "name": "Employee of the Well", "stat": "missions", "goal": 100, "coins": 2500},
]

# --- Missions: goals scale with the number already completed ----------------
# mode "run": best single run. "total": accumulates.
const MISSIONS: Array[Dictionary] = [
	{"id": "score", "text": "Score %d in one run", "mode": "run", "stat": "score", "base": 30, "step": 12, "cap": 400},
	{"id": "kills", "text": "Defeat %d enemies", "mode": "total", "stat": "kills", "base": 8, "step": 4, "cap": 80},
	{"id": "kills1", "text": "Defeat %d enemies in one run", "mode": "run", "stat": "kills", "base": 4, "step": 1, "cap": 30},
	{"id": "coins", "text": "Collect %d coins", "mode": "total", "stat": "coins", "base": 60, "step": 25, "cap": 600},
	{"id": "coins1", "text": "Collect %d coins in one run", "mode": "run", "stat": "coins", "base": 30, "step": 8, "cap": 250},
	{"id": "close", "text": "Get %d close calls", "mode": "total", "stat": "close", "base": 8, "step": 4, "cap": 80},
	{"id": "trick", "text": "Defeat %d enemies with ricochets", "mode": "total", "stat": "trick", "base": 3, "step": 2, "cap": 40},
	{"id": "runs", "text": "Play %d runs", "mode": "total", "stat": "runs", "base": 4, "step": 1, "cap": 12},
	{"id": "power", "text": "Grab %d power-ups", "mode": "total", "stat": "powerups", "base": 4, "step": 2, "cap": 30},
	{"id": "combo", "text": "Reach a %dx combo", "mode": "run", "stat": "combo", "base": 3, "step": 1, "cap": 12},
	{"id": "perks", "text": "Pick %d perks", "mode": "total", "stat": "perks", "base": 2, "step": 1, "cap": 15},
	{"id": "events", "text": "Survive %d well events", "mode": "total", "stat": "events", "base": 2, "step": 1, "cap": 15},
	{"id": "pacifist", "text": "Score %d without a kill", "mode": "run", "stat": "pacifist", "base": 20, "step": 4, "cap": 60},
	{"id": "boss", "text": "Defeat %d bosses", "mode": "total", "stat": "bosses", "base": 1, "step": 1, "cap": 6, "min_biome": 1},
	{"id": "springs", "text": "Bounce %d times", "mode": "total", "stat": "springs", "base": 5, "step": 3, "cap": 50},
]

const DAILY_REWARDS := [50, 75, 100, 150, 200, 300, 500]

const FULL_STAGES := len(BIOMES)
const FULL_UNLOCKS := len(CHARACTERS) + len(GUNS) + len(HATS) + len(TRAILS)
const DEMO := {
	"stages": 3, "upgrade_levels": 2,
	"character": ["pip", "ribbert", "mope", "tango"], "gun": ["blaster", "revolver", "shotgun", "ball"],
	"hat": ["none", "party", "cone", "bucket", "hardhat"], "trail": ["none", "chalk", "ember"],
	"trophies": ["score_25", "score_50", "score_100", "biome_fungus", "kills_10", "close_25", "trick_10", "boss_1", "coins_500", "runs_10", "power_50", "combo_5"],
}


static func available(kind: String, id: String) -> bool:
	return not Device.demo or id in DEMO[kind]


static func stages() -> int:
	return DEMO.stages if Device.demo else BIOMES.size()


static func loop_from() -> int:
	return int(BIOMES[stages()].from) if stages() < BIOMES.size() else LOOP_FROM


static func achievements() -> Array[Dictionary]:
	return ACHIEVEMENTS.filter(func(a: Dictionary) -> bool: return available("trophies", a.id))


static func upgrade_max(u: Dictionary) -> int:
	return mini(u.costs.size(), DEMO.upgrade_levels) if Device.demo else u.costs.size()


static func find(list: Array, id: String) -> Dictionary:
	for d: Dictionary in list:
		if d.id == id:
			return d
	return list[0]


static func biome_index_at(score: int) -> int:
	var idx := 0
	for i in stages():
		if score >= int(BIOMES[i].from):
			idx = i
	if score >= loop_from():
		idx = stages() + int((score - loop_from()) / float(LOOP_LEN))
	return idx


static func biome_start(idx: int) -> int:
	if idx < stages():
		return int(BIOMES[idx].from)
	return loop_from() + (idx - stages()) * LOOP_LEN


static func xp_for_level(level: int) -> int:
	return 60 + level * 35


static func tex(path: String) -> Texture2D:
	var p := "res://assets/sprites/%s.png" % path
	return Art.keep(p) if ResourceLoader.exists(p) else preload("res://icon.svg")
