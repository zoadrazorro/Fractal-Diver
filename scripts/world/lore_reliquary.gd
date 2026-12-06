class_name LoreReliquary
extends RefCounted
## The 89 Lore Archive Chips (strict mathematical poetry, GDD §19.2)
## and the 100 Cryptic Figures of the 10x10 Metafractal Reliquary (GDD §19.3).

const PART_NAMES := {
	1: "Part I: The Sinking of the First Survey Vessel",
	2: "Part II: The Discovery of the Reef-Mind",
	3: "Part III: First Contact with the Diver Below",
	4: "Part IV: The Turning of the Tides & Mindvirus",
	5: "Part V: What Waits at 10,000 m",
	6: "Part VI: Why You Are Still Diving",
}

const FORM_BY_TIER := {
	1: "fib",
	2: "pi_ku",
	3: "golden",
	4: "sestina",
	5: "mirror",
	6: "ouroboros",
}

const LORE_SPECS: Array[Dictionary] = [
	# ── Tier I (13): Fib (1-1-2-3-5-8 syllables) — Part I ─────────────────────
	{
		"tier": 1, "title": "Keel Below Zero",
		"poem": "Down.\nDeep.\nDarker.\nSpirals turn,\neach sea holds a sea,\nthe last one folding into you.",
	},
	{
		"tier": 1, "title": "Launch of Primus-Zero",
		"poem": "Hull.\nSteel.\nPrimus\ndrops its line,\nten thousand meters\nto map the reef before the dark.",
	},
	{
		"tier": 1, "title": "Primeite Singing",
		"poem": "Ping.\nStone.\nCrystal\nhums in primes,\ntwo, three, five, seven,\nthe veins wake up beneath the drill.",
	},
	{
		"tier": 1, "title": "The Compass Lies",
		"poem": "North\nspins\nsideways\nround the Eye,\nneedles pointing down,\neach bearing bends toward the core.",
	},
	{
		"tier": 1, "title": "Lightless Chalk",
		"poem": "Ink.\nBloom.\nLanterns\npaint the wall,\nwhite lines on black glass,\nand shadows count our breathing rate.",
	},
	{
		"tier": 1, "title": "The First Trench",
		"poem": "Drop.\nPlunge.\nWalls close\nlike a throat,\ncold currents drag us,\npast rock that folds in perfect thirds.",
	},
	{
		"tier": 1, "title": "Stations Anchored",
		"poem": "Bolt.\nWeld.\nAnchor\nto the shelf,\nfive bells in the dark,\nso lost crews find a dock to breathe.",
	},
	{
		"tier": 1, "title": "Hull Stress at Dawn",
		"poem": "Creak.\nGroan.\nRivets\nsing with strain,\nhull plates bend inward,\nthe ocean weighs more than our steel.",
	},
	{
		"tier": 1, "title": "Surveyor's Last Log",
		"poem": "Ink.\nSalt.\nRudder\nsnaps at noon,\nthe keel splits in two,\nyet still the echo chart stays clean.",
	},
	{
		"tier": 1, "title": "Sinking of Primus-Zero",
		"poem": "Sink.\nDrift.\nSlowly\nthrough the bloom,\nlamps blink one by one,\ntill only sonar keeps the watch.",
	},
	{
		"tier": 1, "title": "Wreck on the Shelf",
		"poem": "Rust.\nWait.\nEmpty\nviewports stare,\nkrill nest in the bow,\nwhile charts still spin inside the helm.",
	},
	{
		"tier": 1, "title": "Beacon Left Behind",
		"poem": "Pulse.\nBlink.\nSignal\nthrough the silt,\ncall the next sub down,\nsomeone will finish what we drew.",
	},
	{
		"tier": 1, "title": "To the Next Diver",
		"poem": "Take\nthis\nbroken\ngolden chart,\ndive beyond our wreck,\nthe bottom waits to know your name.",
	},

	# ── Tier II (13): Pi-ku (3-1-4-1-5-9 syllables) — Part II ──────────────────
	{
		"tier": 2, "title": "Zero Hum",
		"poem": "Count the deep—\nonce,\nthen forever.\nDown.\nEach zero hums low\non the line where nothing ever ends.",
	},
	{
		"tier": 2, "title": "The Reef Remembers",
		"poem": "Walls breathe slow—\nstone\nthinks in branches.\nWait.\nLeaf-veins of basalt\nspell a proof across the darkened trench.",
	},
	{
		"tier": 2, "title": "Siphonophore Logic",
		"poem": "Roots split twice—\nlight\nfeeds the branches.\nCut\none glowing tendril\nand two sharper minds awake instead.",
	},
	{
		"tier": 2, "title": "Manta Geometry",
		"poem": "Triangles\nglide\nthrough the salt-haze.\nSharp\nwings fold into thirds\nleaving ghosts of light that burn our hull.",
	},
	{
		"tier": 2, "title": "Space-Filling Coil",
		"poem": "Hilbert turns\ntight\nround the rudder.\nOne\ncurve fills all the room\ntill no path remains except through steel.",
	},
	{
		"tier": 2, "title": "Fibonacci Vents",
		"poem": "Bubbles rise\nfast\nfrom the black vents.\nFive,\neight, thirteen, twenty,\ncounting out the heartbeat of the floor.",
	},
	{
		"tier": 2, "title": "Euler's Bridge",
		"poem": "Two paths cross\nhere\nat the station.\nSix\narcs join into one\nyet no diver crosses every span.",
	},
	{
		"tier": 2, "title": "Listening Rock",
		"poem": "Ping the shelf—\nrock\nanswers softly.\nNot\njust echo returned\nbut a question carved in quiet stone.",
	},
	{
		"tier": 2, "title": "Dreaming Lattice",
		"poem": "No fish sleeps\nhere\nin the mid-zone.\nEyes\nof amber gleam bright\nwatching how our lamps sketch out their shape.",
	},
	{
		"tier": 2, "title": "Hungry Proofs",
		"poem": "Math grows teeth\ndown\nin the kelp-vault.\nFlesh\nand formula fuse\nhunting any hull that drifts too near.",
	},
	{
		"tier": 2, "title": "Station Fibonacci",
		"poem": "Brass plates hum\nlow\nwith the Reef-Mind.\nCrew\nhear thoughts in the bulk\nas the steel remembers how to dream.",
	},
	{
		"tier": 2, "title": "Depth Without Floor",
		"poem": "Lead-lines drop\nstraight\npast ten furlongs.\nStill\nthe sounding weight falls\nfinding only stairs that curl below.",
	},
	{
		"tier": 2, "title": "The Reef Speaks",
		"poem": "Stop the screw—\nhear\nwhat the reef says:\n\"You\nare part of the sum\nI have been computing in the dark.\"",
	},

	# ── Tier III (21): Golden Couplets (13 / 8 syllables) — Part III ───────────
	{
		"tier": 3, "title": "Sonar From Ten Kilometers",
		"poem": "A soft chime climbed upward through the boiling sulfur vents,\nanswering right before we pinged.\nWe logged the bearing twice and swore the clock had slipped,\nyet the chime knew our hull callsign.",
	},
	{
		"tier": 3, "title": "The Pre-Echo",
		"poem": "Before my thumb pressed down upon the brass sonar key,\na clear ring swept out through the gloom.\nIt traced our thruster wake before the spark left the wire,\nlike a dark shadow casting light.",
	},
	{
		"tier": 3, "title": "Euler's Furnace",
		"poem": "Where deep Eulerium boils beside the sulfur crest,\nturning cold current into flame,\nbeyond the glowing wall a huge shape held quite still,\nlistening well to every beat.",
	},
	{
		"tier": 3, "title": "Callsign Mirror",
		"poem": "We hailed Primus-Zero upon the emergency band,\nwaiting long for a rescue ship.\nWhat rose out of the trench was our own name word for word,\nspoken back in our captain's voice.",
	},
	{
		"tier": 3, "title": "The Lure in the Ink",
		"poem": "A false crystal burned bright just like a lamp in the silt,\ndrawing lost divers off the line.\nBehind the glowing lure the angler waited in gloom,\njaws tuned close to our sonar pitch.",
	},
	{
		"tier": 3, "title": "Dragon-Curve Blindspot",
		"poem": "The squid folded its arms along a sharp ninety turn,\nhiding half of our beams in ink.\nYet past the boiling cloud a clear ping cut clean and straight,\nfrom a hull vast beyond our own.",
	},
	{
		"tier": 3, "title": "Urchin Vault",
		"poem": "Stone sentinels guard all the old surveyor coffers,\nturning slow on their hollow doors.\nInside the sponge of rock we found a brass-ringed chart,\nolder far than a thousand tides.",
	},
	{
		"tier": 3, "title": "Weierstrass Chase",
		"poem": "No straight line stays true where the hammerhead darts wild,\njagging fast past the shaking helm.\nOnly an anchor hook can pin its wild course in place,\nwhile the great hull waits far below.",
	},
	{
		"tier": 3, "title": "The Cardioid Shadow",
		"poem": "The screen bent toward the cardioid shape in dark stone,\nwarping straight gridlines into arcs.\nBeneath its trailing bulbs a calm geometry glowed,\ncarving peace in the roaring storm.",
	},
	{
		"tier": 3, "title": "Vera's Calculation",
		"poem": "Vera wired six core banks to solve the deep Abyss,\nhunting hard for a closed-form root.\nShe fed the reef's own pings into the core bus all night,\ntill the proof woke and spoke her name.",
	},
	{
		"tier": 3, "title": "Birth of the Lamprey",
		"poem": "Bright purple sparks leaked out from the hot logic rack,\ncoiling fast into living wire.\nThe first Mindvirus lamprey latched onto the brass pipe,\ndrinking power to stay alive.",
	},
	{
		"tier": 3, "title": "The Infected Equation",
		"poem": "Do not take a self-folding proof for dead ink on glass:\nit rewrites any mind that reads.\nWhen Vera closed the switch on that last cold integral,\nhalf the ship lost its proper shape.",
	},
	{
		"tier": 3, "title": "Silhouette at 4,500 m",
		"poem": "Through static thick as sand we glimpsed the distant keel,\nmatching well every welded seam.\nIt bore our ballast tanks and bore our own bow-tube scar,\nscaled ten times past our tiny frame.",
	},
	{
		"tier": 3, "title": "The Pilot Glyph",
		"poem": "Zooming the low-band trace we marked one bright glowing ring,\ncentered deep in the conning bay.\nA single lowercase mark burned steady in the dark,\nsmall and round as a beating heart.",
	},
	{
		"tier": 3, "title": "First Dialogue",
		"poem": "We tapped three primes in Morse upon the outer steel dome,\nhoping still for a human sign.\nThree primes came rattling back through bone and plates all at once,\nplus a fourth that we had not sent.",
	},
	{
		"tier": 3, "title": "Why It Waits",
		"poem": "It never climbed to meet us though its screw dwarfed our own,\nanchored fast at the deepest point.\nAs if a mirror moves alone when someone draws near,\nwaiting long for the dive to end.",
	},
	{
		"tier": 3, "title": "Tethered Minds",
		"poem": "Our helm hand swore he felt a second grip on the wheel,\nsteering clean through the razor reef.\nWhen fear spiked high our charge along the firing curve,\nsomething deep held our barrel true.",
	},
	{
		"tier": 3, "title": "The Unspoken Warning",
		"poem": "Three pings, a pause, five pings, then silence fell on the band,\ndrumming hard through the iron hull.\nOnly weeks later did we learn the code meant \"turn back\",\nor perhaps \"hurry, come below.\"",
	},
	{
		"tier": 3, "title": "Fractured Logbook",
		"poem": "Half of our archive chips now carry dates years ahead,\nsigned by hands that we recognize.\nEach margin note is penned in our own helmsman's neat script,\nclaiming he never left the deep.",
	},
	{
		"tier": 3, "title": "Crossing the Boundary",
		"poem": "Four thousand five hundred down, daylight is just a myth,\nonly amber cores burn out bright.\nWe slipped inside the trench and heard the Diver wake,\nhunting nothing except our trail.",
	},
	{
		"tier": 3, "title": "Promise in the Deep",
		"poem": "We turned the prow toward Mandel while the sirens sang,\nleaving bright beacons at our stern.\n\"Wait for the next descent,\" we pulsed into the black sea,\nand the deep echoed \"We wait here.\"",
	},

	# ── Tier IV (21): Sestina (6-line stanzas, 6 1 5 2 4 3 spiral) — Part IV ─
	# Cycle A: [tide, code, hull, void, song, deep]
	{
		"tier": 4, "title": "First Turn of the Tide",
		"poem": "Between each undock shifts the breathing tide,\nrewriting trenches with a restless code.\nSteel groans as pressure tests the riveted hull,\nwhile sparks of purple bloom across the void.\nOnly the whales remember the old song,\ndrifting above the cold, unmeasured deep.",
	},
	{
		"tier": 4, "title": "Second Turn: The Maze Rebuilds",
		"poem": "No map survives a passage through the deep,\nfor every rock obeys the turning tide.\nA diver trusts the beacon and the song,\nyet hallways twist inside the reef's own code.\nOur sensors catch an echo in the void,\nwhile teeth of violet gnaw upon the hull.",
	},
	{
		"tier": 4, "title": "Third Turn: Hull Devoured",
		"poem": "At dusk the Mindvirus claimed another hull,\ndragging its twisted ribs into the deep.\nNo lantern shines across the hungry void,\nwhose laws rewrite the current and the tide.\nIts crew had tried to parse the living code,\nand vanished singing that infectious song.",
	},
	{
		"tier": 4, "title": "Fourth Turn: Choir of the Infected",
		"poem": "Listen: the lamprey hums a borrowed song,\ncarved from the memories of a lost hull.\nIt threads its needles through our logic code,\ncalling our fallen comrades from the deep.\nEach time we dock we dread the coming tide,\nand check what slipped behind us from the void.",
	},
	{
		"tier": 4, "title": "Fifth Turn: Immune Tide",
		"poem": "Giant shapes move where light fails in the void,\nuntouched by fever and its fevered song.\nVoidwhales patrol the fractures of the tide,\ngrazing near wrecks of every fallen hull.\nThey swallow whole infinities down deep,\nand breathe out blue-black gas instead of code.",
	},
	{
		"tier": 4, "title": "Sixth Turn: The Siphon Pact",
		"poem": "Brave divers learn to read the whale's cold code,\napproaching gently through the quiet void.\nOne careful siphon drawn out from the deep\nbrings fuel that powers weapons past the song—\nbut over-draw, and wrath will split the hull,\nas Matriarchs wake to tear apart the tide.",
	},

	# Cycle B: [whale, light, vein, glass, spore, rift]
	{
		"tier": 4, "title": "Pod Above the Trench",
		"poem": "Silent and vast glides the grazing great whale,\ndraped in a shadow that consumes all light.\nBeside its flank runs a glowing vein\nof condensed gas behind living glass.\nAbove it drifts a single violet spore,\ntesting the air along the basalt rift.",
	},
	{
		"tier": 4, "title": "The Violet Spore",
		"poem": "A drifting spark escapes the canyon rift,\nswearing it carries greetings from the whale.\nTrust not the bloom of any purple spore,\nfor it unweaves the lamp's protective light.\nIt turns the cockpit viewport into glass,\nand slips like mercury inside a vein.",
	},
	{
		"tier": 4, "title": "The Shattered Glass",
		"poem": "Recursive Dominion taps a silver vein,\nwhile three warbands are circling the rift.\nLook through the frost across the armored glass:\nNull Covenant prays beside a sleeping whale,\nand Voidbound raiders cut our running light,\nharvesting armor plated with the spore.",
	},
	{
		"tier": 4, "title": "Siphon at Midnight",
		"poem": "Hold breath and steady on the silver spore,\neasing the harpoon past the glowing vein.\nKeep sonar dark; kill every beacon light,\nlest echoes wake the sleeping canyon rift.\nOne breath of gas drawn cleanly from the whale\nfrees Tier Five power sealed behind the glass.",
	},
	{
		"tier": 4, "title": "Vein of Infinity",
		"poem": "What surges hot behind obsidian glass\nis swallowed time, distilled from rogue spore.\nNo ordinary engine holds a whale,\nnor channels lightning through a hollow vein.\nYet Voidic chambers bridge the final rift,\nturning the dark itself to weapon light.",
	},
	{
		"tier": 4, "title": "When Light Fails",
		"poem": "Should greed betray the covenant of light,\nthe Matriarch shatters armor like thin glass.\nHer boom collapses trenches into rift,\nerasing glyph and hull like scattered spore.\nOnly cold silence stays inside the vein,\nto mark the passing of the angry whale.",
	},

	# Cycle C: [bone, pulse, gate, salt, mask, zero]
	{
		"tier": 4, "title": "Lorenz Butterfly",
		"poem": "Attractor schools weave ribbons round the bone\nof sunken masts, obeying chaotic pulse.\nThey flicker sideways past the artifact gate,\nleaving a wake of silver-glittering salt.\nThe Penrose crab adjusts its tiled mask,\nlearning each blow until its gauge reads zero.",
	},
	{
		"tier": 4, "title": "Zero Tolerance",
		"poem": "Entropic beams reduce the shield to zero,\nstripping adaptive plates down to the bone.\nThe crab retreats behind a shifting mask,\nno armor holding out against the pulse.\nAcross the brine and incandescent salt,\nwe carve an open passage to the gate.",
	},
	{
		"tier": 4, "title": "Behind the Mask",
		"poem": "Beyond Tier Four waits no forgiving gate,\nforged transponders fall steadily to zero.\nA pilot docks in brine and stinging salt,\nand feels cold whispers crawling down the bone.\nThe station lamps blink to a foreign pulse,\nwhile Mindvirus wears an ally's mask.",
	},
	{
		"tier": 4, "title": "The Salt Labyrinth",
		"poem": "At times the virus slips behind a mask,\nwaiting in ambush by the inner gate.\nBarbed barracudas hunt along the pulse,\ncounting our ammo clips down toward zero.\nA golden theorem welds itself to bone\nacross the blood and rust and bitter salt.",
	},
	{
		"tier": 4, "title": "Hydra's Pulse",
		"poem": "Across the brine and incandescent salt,\nwe char the hydra's pale, fractal mask.\nSever one Peano neck and burn the bone,\nbefore two fresher heads surge through the gate.\nFire answers fire down the tunnel zero,\nin rhythmic, brutal, unforgiving pulse.",
	},
	{
		"tier": 4, "title": "Collatz Gate",
		"poem": "We time the lance upon the waning pulse,\nwhile odd and even swirl in stinging salt.\nFour, two, and one—never reaching zero,\nthe cuttle sheds its camouflage and mask.\nIt drops its guard beside the Riemann gate,\nand yields its core of calcified bone.",
	},

	# Envoi / Coda Stanzas (3)
	{
		"tier": 4, "title": "Envoi I: The Turning Sea",
		"poem": "Let station bells ring out across the tide,\nand guard the hull against the creeping code.\nNo Mindvirus can claim the steady void\nso long as divers keep the whales' own song\nand carry home the lantern from the deep\nbefore the next rotation turns the tide.",
	},
	{
		"tier": 4, "title": "Envoi II: The Matriarch's Mercy",
		"poem": "Beside the rift we bow before the whale,\nborrowing quiet thunder from its vein.\nBeneath our glass we shield a tiny light\nfrom every drifting, violet-coated spore—\na fragile flame that survives every rift\nand keeps its promise to the sleeping whale.",
	},
	{
		"tier": 4, "title": "Envoi III: Toward Riemann",
		"poem": "Below the gate we shed the borrowed mask,\ntrusting our steel, our theorem, and our bone.\nThough Tide and virus hammer on the pulse,\nour course descends past one and past the zero,\ndriven through current, pressure, ink, and salt,\nto find what waits beyond the final gate.",
	},

	# ── Tier V (13): Mirror Poems (Palindromic by line) — Part V ──────────────
	{
		"tier": 5, "title": "Threshold of Riemann",
		"poem": "At seven thousand meters, light surrenders.\nZetacite hums in quiet corridors.\nPressure weighs heavier than memory.\nThe hull remembers every former dive.\nPressure weighs heavier than memory.\nZetacite hums in quiet corridors.\nAt seven thousand meters, light surrenders.",
	},
	{
		"tier": 5, "title": "The Stillness Below",
		"poem": "No krill swarms dare this altitude of stone.\nEven the currents pause to listen.\nThe whale-pods drift like cathedral shadows.\nOnly our thruster whispers in the dark.\nThe whale-pods drift like cathedral shadows.\nEven the currents pause to listen.\nNo krill swarms dare this altitude of stone.",
	},
	{
		"tier": 5, "title": "Where Zooming Stops",
		"poem": "Every wall here unfolds no further.\nThe fractal narrows to a single lens.\nWe watch the margins straighten into steel.\nAt ten thousand meters, recursion rests.\nWe watch the margins straighten into steel.\nThe fractal narrows to a single lens.\nEvery wall here unfolds no further.",
	},
	{
		"tier": 5, "title": "The Convergence Point",
		"poem": "All trenches pour into one quiet basin.\nSonar returns a shape we recognize.\nNot coral, not basalt, not living reef—\na submarine anchored at the world's root.\nNot coral, not basalt, not living reef—\nSonar returns a shape we recognize.\nAll trenches pour into one quiet basin.",
	},
	{
		"tier": 5, "title": "Scaled in Our Image",
		"poem": "Look at the prow: it wears our own silhouette.\nLook at the fins: our hull, magnified.\nEach hardpoint matches what we chose to fit.\nIt built itself from the diver who arrived.\nEach hardpoint matches what we chose to fit.\nLook at the fins: our hull, magnified.\nLook at the prow: it wears our own silhouette.",
	},
	{
		"tier": 5, "title": "Phase One: Call and Response",
		"poem": "We ping the dark to measure what awaits.\nThe dark pings back with rings of amber fire.\nEvery question becomes a blade of sound.\nTo see the giant, we must teach it where we are.\nEvery question becomes a blade of sound.\nThe dark pings back with rings of amber fire.\nWe ping the dark to measure what awaits.",
	},
	{
		"tier": 5, "title": "Phase Two: The Mirror Loadout",
		"poem": "When lasers flash, its batteries reply.\nIt borrows every weapon from our rack.\nNo trick remains uncopied in the deep.\nYou fight the sum of everything you built.\nNo trick remains uncopied in the deep.\nIt borrows every weapon from our rack.\nWhen lasers flash, its batteries reply.",
	},
	{
		"tier": 5, "title": "The Cockpit Glyph",
		"poem": "Through cracking armor shines a single letter.\nThe pilot glyph expands across the screen.\nInside the 'o' lies neither bone nor wire—\nonly another ocean waiting to be dived.\nInside the 'o' lies neither bone nor wire—\nThe pilot glyph expands across the screen.\nThrough cracking armor shines a single letter.",
	},
	{
		"tier": 5, "title": "Who Was the First",
		"poem": "The last Surveyor never turned around.\nThey reached the floor and found the surface there.\nThey became the sentinel at ten kilometers.\nNow every newcomer meets their own reflection.\nThey became the sentinel at ten kilometers.\nThey reached the floor and found the surface there.\nThe last Surveyor never turned around.",
	},
	{
		"tier": 5, "title": "Recursion Detected",
		"poem": "The title types itself in amber letters.\nBottom and top exchange their coordinates.\nThe sea you conquered opens underneath.\nOrder Two begins where Order One concludes.\nThe sea you conquered opens underneath.\nBottom and top exchange their coordinates.\nThe title types itself in amber letters.",
	},
	{
		"tier": 5, "title": "Zetacite Oath",
		"poem": "White violet ore burns colder than the ice.\nOne crystal holds an echo of the Seed.\nBind it to steel and step beyond the tier.\nNothing we learned is ever left behind.\nBind it to steel and step beyond the tier.\nOne crystal holds an echo of the Seed.\nWhite violet ore burns colder than the ice.",
	},
	{
		"tier": 5, "title": "The Weight of the Deep",
		"poem": "Seven atmospheres crush the timid frame.\nYet balanced hulls grow steadier with depth.\nFear leaves the cockpit when the math aligns.\nYou were forged for ten thousand meters down.\nFear leaves the cockpit when the math aligns.\nYet balanced hulls grow steadier with depth.\nSeven atmospheres crush the timid frame.",
	},
	{
		"tier": 5, "title": "Into the Seed",
		"poem": "Kill the running lights and drop the final weight.\nAhead, the Diver Below turns its bow.\nOne duel remains before the loop unfolds.\nLook in the mirror and fire your opening ping.\nOne duel remains before the loop unfolds.\nAhead, the Diver Below turns its bow.\nKill the running lights and drop the final weight.",
	},

	# ── Seed (8): Ouroboros (opening == closing line) — Part VI ───────────────
	{
		"tier": 6, "title": "Order Two",
		"poem": "The bottom of the sea is another top.\nWe fell ten thousand meters through the frost,\nonly to surface in a deeper dawn;\nfor even inside the cockpit's single ring,\na smaller diver plunges through the frost—\nthe bottom of the sea is another top.",
	},
	{
		"tier": 6, "title": "The Shattered Prism",
		"poem": "We broke the Metafractal into a hundred shards.\nToo bright for one lone pilot's eyes to bear,\nwe hid the pieces through the dark and deep;\neach shard a miniature of all the shards,\nuntil some stubborn hand collects the hundred,\nwe broke the Metafractal into a hundred shards.",
	},
	{
		"tier": 6, "title": "Why We Left Breadcrumbs",
		"poem": "Not to imprison you, but so you could leave.\nFifty-five buried in the shifting reef,\ntwenty-one sealed in artifacts of glass,\nthirteen in beasts, eight in riddles, three in Seed—\na staircase built of fragments so you could leave,\nnot to imprison you, but so you could leave.",
	},
	{
		"tier": 6, "title": "The First Infinity",
		"poem": "Aleph-Null opens when the hundred lock as one.\nTen trials measuring navigation, light, and flame,\nfive plagues, one beacon, and a living heart\nforged from the hundred figures locking into one.\nOnly the diver who remembers every pillar\nAleph-Null opens when the hundred lock as one.",
	},
	{
		"tier": 6, "title": "Pilot and Vessel",
		"poem": "I am the hull, and the hull is the sea.\nMy veins run Primeite and my breath is charge;\neach scar on iron maps a trench I crossed.\nIn miniature: I am the hull, and the sea—\nand every ping that echoes back to me\nI am the hull, and the hull is the sea.",
	},
	{
		"tier": 6, "title": "Singularity Ignition",
		"poem": "Zero fuel required when the infinite ignites.\nFrom Primus to Riemann, from rift to artifact,\ndistance collapses where the drive takes hold.\nRemember only where your keel has been:\nzero fuel, infinite return, the drive ignites—\nzero fuel required when the infinite ignites.",
	},
	{
		"tier": 6, "title": "Infinite Returns",
		"poem": "After Aleph-Null waits Aleph-One, and then Two.\nEach cycle sharpens steel by seven percent,\neach ore ascends an order in the dark.\nAgain: Aleph-One climbs after Null, then Two,\nfor ladders built of numbers have no end—\nafter Aleph-Null waits Aleph-One, and then Two.",
	},
	{
		"tier": 6, "title": "The Final Chip: Aleph",
		"poem": "Why are you still diving when the chart is full?\nBecause an infinite sea holds infinite shores,\nand every glyph now carries Aleph's mark.\nInside the question lives the answer full:\nwe dive because the ocean answers back—\nwhy are you still diving when the chart is full?",
	},
]

const FIGURE_SPECS_NON_ABYSS := {
	"artifact": [
		{"tier": 1, "name": "The Sierpinski Triangle", "glyph": "△", "stratum": 1, "mod": "calm_currents", "hint": "Recovered from a Tier I Artifact stratum."},
		{"tier": 1, "name": "The Cantor Dust Coin", "glyph": "·", "stratum": 2, "mod": "echo_rich", "hint": "Recovered from a Tier I Artifact clear."},
		{"tier": 1, "name": "The Koch Snowflake", "glyph": "❄", "stratum": 3, "mod": "dense_ore", "hint": "Crystallized at the end of a Tier I Artifact."},
		{"tier": 1, "name": "The Golden Spiral", "glyph": "φ", "stratum": 3, "mod": "bountiful", "hint": "Awarded inside a Tier I Golden Formation."},
		{"tier": 1, "name": "The Peano Loop", "glyph": "∞", "stratum": 4, "mod": "krill_surge", "hint": "Looted from a Tier I Artifact vault."},
		{"tier": 2, "name": "The Dragon Fold", "glyph": "⚡", "stratum": 2, "mod": "volatile_currents", "hint": "Found inside a Tier II Artifact run."},
		{"tier": 2, "name": "The Hilbert Knot", "glyph": "⌗", "stratum": 3, "mod": "sonar_static", "hint": "Recovered from a Tier II Labyrinth."},
		{"tier": 2, "name": "The Apollonian Seal", "glyph": "◎", "stratum": 4, "mod": "predator_den", "hint": "Forged in a Tier II Artifact completion."},
		{"tier": 2, "name": "The Euler Bridge Shard", "glyph": "⋈", "stratum": 5, "mod": "thermal_vent", "hint": "Discovered in a Tier II Klein Formation."},
		{"tier": 3, "name": "The Julia Seed", "glyph": "✦", "stratum": 3, "mod": "void_echo", "hint": "Extracted from a Tier III Artifact."},
		{"tier": 3, "name": "The Menger Prism", "glyph": "▣", "stratum": 4, "mod": "high_pressure", "hint": "Sealed in a Tier III Catacomb."},
		{"tier": 3, "name": "The Mobius Ribbon", "glyph": "∞", "stratum": 5, "mod": "recursive", "hint": "Turned once inside a Tier III Mobius run."},
		{"tier": 3, "name": "The Weierstrass Spike", "glyph": "⋀", "stratum": 6, "mod": "entropic_drift", "hint": "Recovered from a Tier III Leviathan run."},
		{"tier": 4, "name": "The Lorenz Attractor", "glyph": "⌘", "stratum": 4, "mod": "strange_currents", "hint": "Caught inside a Tier IV Artifact storm."},
		{"tier": 4, "name": "The Penrose Tile", "glyph": "❖", "stratum": 5, "mod": "adaptive_swarm", "hint": "Recovered from an aperiodic Tier IV Hall."},
		{"tier": 4, "name": "The Collatz Chain", "glyph": "⊢", "stratum": 6, "mod": "mindvirus_bloom", "hint": "Claimed from a Tier IV Artifact boss."},
		{"tier": 4, "name": "The Klein Chalice", "glyph": "⚱", "stratum": 7, "mod": "recursive", "hint": "Extracted from a nested Tier IV Artifact."},
		{"tier": 5, "name": "The Mandelbrot Cardioid", "glyph": "❦", "stratum": 5, "mod": "dark_abyss", "hint": "Recovered from a Tier V Artifact."},
		{"tier": 5, "name": "The Riemann Horizon", "glyph": "ζ", "stratum": 6, "mod": "entropic_drift", "hint": "Found in a Tier V Legendary Artifact."},
		{"tier": 5, "name": "The Voidic Torus", "glyph": "◯", "stratum": 7, "mod": "void_echo", "hint": "Won from a Tier V Torus Formation."},
		{"tier": 5, "name": "The Elite Meta-Shard", "glyph": "✧", "stratum": 8, "mod": "mindvirus_bloom", "hint": "Guaranteed roll from an Elite Artifact."},
	],
	"bestiary": [
		{"tier": 1, "enemy_id": "koch_krill", "milestone": "kill", "required": 10, "name": "The Krill Crown", "glyph": "✶", "hint": "Bestiary: defeat 10 Koch Krill swarms."},
		{"tier": 1, "enemy_id": "cantor_jelly", "milestone": "scan_or_kill", "name": "The Cantor Comb", "glyph": "☷", "hint": "Bestiary: unlock Cantor Jelly weakness (3 scans or 5 kills)."},
		{"tier": 1, "enemy_id": "logarithmic_nautilus", "milestone": "scan_or_kill", "name": "The Nautilus Helix", "glyph": "🐚", "hint": "Bestiary: unlock Logarithmic Nautilus weakness."},
		{"tier": 2, "enemy_id": "l_system_siphonophore", "milestone": "scan_or_kill", "name": "The Branching Root", "glyph": "⑂", "hint": "Bestiary: unlock L-System Siphonophore weakness."},
		{"tier": 2, "enemy_id": "sierpinski_manta", "milestone": "scan_or_kill", "name": "The Manta Gasket", "glyph": "▽", "hint": "Bestiary: unlock Sierpinski Manta weakness."},
		{"tier": 2, "enemy_id": "hilbert_eel", "milestone": "scan_or_kill", "name": "The Space-Filling Coil", "glyph": "∿", "hint": "Bestiary: unlock Hilbert Eel weakness."},
		{"tier": 3, "enemy_id": "dragon_curve_squid", "milestone": "scan_or_kill", "name": "The Dragon Fold-Wing", "glyph": "🐉", "hint": "Bestiary: unlock Dragon-Curve Squid weakness."},
		{"tier": 3, "enemy_id": "menger_urchin", "milestone": "scan_or_kill", "name": "The Hollow Sponge", "glyph": "▩", "hint": "Bestiary: unlock Menger Urchin weakness."},
		{"tier": 3, "enemy_id": "julia_anglerfish", "milestone": "scan_or_kill", "name": "The Hypnotic Bulb", "glyph": "☀", "hint": "Bestiary: unlock Julia Anglerfish weakness."},
		{"tier": 3, "enemy_id": "mindvirus_lamprey", "milestone": "kill", "required": 1, "name": "The Magenta Parasite", "glyph": "☣", "hint": "Bestiary: purge a Mindvirus Lamprey."},
		{"tier": 1, "enemy_id": "apollonian_grouper", "milestone": "kill", "required": 1, "name": "The Circle-Packed Jaw", "glyph": "◉", "hint": "Bestiary: defeat the Apollonian Grouper miniboss."},
		{"tier": 3, "enemy_id": "mandelbrot_leviathan", "milestone": "kill", "required": 1, "name": "The Cardioid Serpent", "glyph": "🐉", "hint": "Bestiary: slay the Mandelbrot Leviathan."},
		{"tier": 5, "enemy_id": "voidwhale_matriarch", "milestone": "kill_or_scan", "name": "The Voidic Crown", "glyph": "♛", "hint": "Bestiary: scan or defeat the Voidwhale Matriarch."},
	],
	"riddle": [
		{"tier": 3, "riddle_id": "silent_kraken", "flag": "silent_kraken", "name": "The Silent Passage", "glyph": "◌", "hint": "Riddle I: Drift past a Leviathan without firing or pinging."},
		{"tier": 2, "riddle_id": "low2_no_armor", "flag": "low2_no_armor", "name": "The Unarmored Keel", "glyph": "◇", "hint": "Riddle II: Reach Low II in Tier II+ with zero armor modules fitted."},
		{"tier": 5, "riddle_id": "clean_siphon", "flag": "clean_siphon", "name": "The Gentle Breath", "glyph": "≈", "hint": "Riddle III: Siphon Voidic Gas from a Voidwhale without waking the pod."},
		{"tier": 1, "riddle_id": "perfect_lock_streak", "flag": "perfect_lock_streak", "name": "The Fivefold Key", "glyph": "⚿", "hint": "Riddle IV: Chain 5 perfect Phase-Locks in a row."},
		{"tier": 2, "riddle_id": "sonar_echo_riddle", "flag": "sonar_echo_riddle", "name": "The Twenty-First Ping", "glyph": "◎", "hint": "Riddle V: Complete the sonar call-and-response (21 pings)."},
		{"tier": 3, "riddle_id": "desperation_redline", "flag": "desperation_redline", "name": "The Zero-Charge Spark", "glyph": "⚡", "hint": "Riddle VI: Strike at the redline peak of the Desperation Curve."},
		{"tier": 4, "riddle_id": "hull_glyph_cipher", "flag": "hull_glyph_cipher", "name": "The Palimpsest Cipher", "glyph": "§", "hint": "Riddle VII: Decode 13 Lore Archive chips to uncover the hull cipher."},
		{"tier": 4, "riddle_id": "zero_cargo_deep", "flag": "zero_cargo_deep", "name": "The Empty Hold", "glyph": "□", "hint": "Riddle VIII: Enter Tier IV+ with an empty mineral hold."},
	],
	"seed": [
		{"tier": 6, "stage": "approach", "name": "The Convergence Lens", "glyph": "◈", "hint": "The Seed: Found at the threshold of 10,000 m."},
		{"tier": 6, "stage": "echo_mirror", "name": "The Mirrored Cockpit", "glyph": "o", "hint": "The Seed: Revealed during Phase II of The Diver Below."},
		{"tier": 6, "stage": "victory", "name": "The Recursion Keystone", "glyph": "⟳", "hint": "The Seed: Claimed when RECURSION DETECTED sounds."},
	],
}

const ABYSS_LANDMARKS: Array[String] = [
	"reef_ledge",
	"sonar_alcove",
	"trench_shelf",
	"station_vault",
	"kelp_arch",
	"geode_pocket",
	"current_eddy",
	"thermal_vent",
	"basalt_spire",
	"mirror_basin",
	"abyssal_shelf",
]

const ABYSS_ADJECTIVES: Array[String] = [
	"Sunlit", "Cantor", "Eulerian", "Mandel", "Riemann",
]

const ABYSS_NOUNS: Array[String] = [
	"Coin", "Spindle", "Lattice", "Compass", "Prism",
	"Pendulum", "Chime", "Astrolabe", "Sextant", "Sigil", "Relic",
]

const ABYSS_GLYPHS: Array[String] = [
	"◈", "◇", "❖", "◎", "△", "▽", "✶", "✦", "⌘", "⊕", "⊗",
]

static var _lore_cache: Array[Dictionary] = []
static var _figure_cache: Array[Dictionary] = []

static var LORE_CHIPS: Array[Dictionary]:
	get:
		return _ensure_lore()

static var CRYPTIC_FIGURES: Array[Dictionary]:
	get:
		return _ensure_figures()


static func _ensure_lore() -> Array[Dictionary]:
	if not _lore_cache.is_empty():
		return _lore_cache
	for i in LORE_SPECS.size():
		var sp: Dictionary = LORE_SPECS[i]
		var idx := i + 1
		var t := int(sp["tier"])
		_lore_cache.append({
			"id": "lore_%02d" % idx,
			"index": idx,
			"tier": t,
			"form": str(FORM_BY_TIER.get(t, "fib")),
			"part": str(PART_NAMES.get(t, "")),
			"title": str(sp["title"]),
			"poem": str(sp["poem"]),
		})
	return _lore_cache


static func _ensure_figures() -> Array[Dictionary]:
	if not _figure_cache.is_empty():
		return _figure_cache
	var idx := 0
	# 55 Abyss figures: 11 per tier I..V with deterministic sublevel & landmark affinity.
	for t in range(1, 6):
		var sub_cnt := 6 if t >= 4 else 3
		for j in 11:
			var sub := (j * 2 + t) % sub_cnt
			var lm := ABYSS_LANDMARKS[j]
			_figure_cache.append({
				"id": "fig_%03d" % idx,
				"index": idx,
				"number": idx + 1,
				"row": idx / 10,
				"col": idx % 10,
				"category": "abyss",
				"tier": t,
				"sublevel": sub,
				"landmark": lm,
				"name": "The %s %s" % [ABYSS_ADJECTIVES[t - 1], ABYSS_NOUNS[j]],
				"glyph": ABYSS_GLYPHS[j],
				"hint": "Tier %d Sublevel %d (%s)" % [t, sub + 1, lm.replace("_", " ")],
			})
			idx += 1

	# 21 Artifact figures
	for sp in (FIGURE_SPECS_NON_ABYSS["artifact"] as Array):
		var d: Dictionary = sp
		_figure_cache.append({
			"id": "fig_%03d" % idx,
			"index": idx,
			"number": idx + 1,
			"row": idx / 10,
			"col": idx % 10,
			"category": "artifact",
			"tier": int(d["tier"]),
			"stratum_affinity": int(d["stratum"]),
			"modifier_affinity": str(d["mod"]),
			"name": str(d["name"]),
			"glyph": str(d["glyph"]),
			"hint": str(d["hint"]),
		})
		idx += 1

	# 13 Bestiary figures
	for sp in (FIGURE_SPECS_NON_ABYSS["bestiary"] as Array):
		var d: Dictionary = sp
		_figure_cache.append({
			"id": "fig_%03d" % idx,
			"index": idx,
			"number": idx + 1,
			"row": idx / 10,
			"col": idx % 10,
			"category": "bestiary",
			"tier": int(d["tier"]),
			"enemy_id": str(d["enemy_id"]),
			"milestone": str(d["milestone"]),
			"required": int(d.get("required", 0)),
			"name": str(d["name"]),
			"glyph": str(d["glyph"]),
			"hint": str(d["hint"]),
		})
		idx += 1

	# 8 Riddle figures
	for sp in (FIGURE_SPECS_NON_ABYSS["riddle"] as Array):
		var d: Dictionary = sp
		_figure_cache.append({
			"id": "fig_%03d" % idx,
			"index": idx,
			"number": idx + 1,
			"row": idx / 10,
			"col": idx % 10,
			"category": "riddle",
			"tier": int(d["tier"]),
			"riddle_id": str(d["riddle_id"]),
			"flag_key": str(d["flag"]),
			"name": str(d["name"]),
			"glyph": str(d["glyph"]),
			"hint": str(d["hint"]),
		})
		idx += 1

	# 3 Seed figures
	for sp in (FIGURE_SPECS_NON_ABYSS["seed"] as Array):
		var d: Dictionary = sp
		_figure_cache.append({
			"id": "fig_%03d" % idx,
			"index": idx,
			"number": idx + 1,
			"row": idx / 10,
			"col": idx % 10,
			"category": "seed",
			"tier": int(d["tier"]),
			"stage": str(d["stage"]),
			"name": str(d["name"]),
			"glyph": str(d["glyph"]),
			"hint": str(d["hint"]),
		})
		idx += 1

	return _figure_cache


## Look up a Lore Archive chip by 1-based index (1..89) or string id ("lore_01".."lore_89").
static func get_lore(idx_or_id) -> Dictionary:
	var chips := _ensure_lore()
	if idx_or_id is int:
		var idx := int(idx_or_id)
		if idx >= 1 and idx <= chips.size():
			return chips[idx - 1].duplicate(true)
		return {}
	var key := str(idx_or_id).strip_edges()
	if key == "":
		return {}
	if key.is_valid_int():
		var num := int(key)
		if num >= 1 and num <= chips.size():
			return chips[num - 1].duplicate(true)
	for c in chips:
		if str(c["id"]) == key:
			return c.duplicate(true)
	return {}


## Look up a Cryptic Figure by 0-based index (0..99) or string id ("fig_000".."fig_099").
static func get_figure(idx_or_id) -> Dictionary:
	var figs := _ensure_figures()
	if idx_or_id is int:
		var idx := int(idx_or_id)
		if idx >= 0 and idx < figs.size():
			return figs[idx].duplicate(true)
		return {}
	var key := str(idx_or_id).strip_edges()
	if key == "":
		return {}
	if key.is_valid_int():
		var num := int(key)
		if num >= 0 and num < figs.size():
			return figs[num].duplicate(true)
	for f in figs:
		if str(f["id"]) == key:
			return f.duplicate(true)
	return {}


## Check all 8 Riddle conditions against `game_state` and return newly eligible figure IDs.
static func check_riddle_unlocks(game_state) -> Array[String]:
	var out: Array[String] = []
	if game_state == null:
		return out
	var collected: Dictionary = {}
	var raw_col: Variant = game_state.get("collected_figures")
	if raw_col is Dictionary:
		collected = raw_col as Dictionary
	var flags: Dictionary = {}
	var raw_flags: Variant = game_state.get("bestiary_riddle_flags")
	if raw_flags is Dictionary:
		flags = raw_flags as Dictionary
	var stats_d: Dictionary = {}
	var raw_stats: Variant = game_state.get("stats")
	if raw_stats is Dictionary:
		stats_d = raw_stats as Dictionary
	var lore_d: Dictionary = {}
	var raw_lore: Variant = game_state.get("unlocked_lore")
	if raw_lore is Dictionary:
		lore_d = raw_lore as Dictionary

	var cur_tier := int(game_state.get("current_tier")) if game_state.get("current_tier") != null else 1
	var cur_sub := int(game_state.get("current_sublevel")) if game_state.get("current_sublevel") != null else 0
	var is_docked := bool(game_state.get("docked")) if game_state.get("docked") != null else false
	var cargo_amt := int(game_state.get("cargo_ore")) if game_state.get("cargo_ore") != null else 0
	var v_gas := float(game_state.get("voidic_gas")) if game_state.get("voidic_gas") != null else 0.0

	for f in _ensure_figures():
		if str(f["category"]) != "riddle":
			continue
		var fid := str(f["id"])
		if collected.has(fid) and bool(collected[fid]):
			continue
		var rid := str(f.get("riddle_id", ""))
		var flag_key := str(f.get("flag_key", rid))
		var met := bool(flags.get(flag_key, false)) or bool(flags.get(rid, false))
		if not met:
			match rid:
				"silent_kraken":
					met = bool(flags.get("silent_running", false))
				"low2_no_armor":
					if cur_tier >= 2 and cur_sub >= 2 and not is_docked:
						met = not _has_any_armor_fitted(game_state)
				"clean_siphon":
					met = bool(flags.get("voidwhale_siphon", false)) or v_gas >= 1.0
				"perfect_lock_streak":
					met = int(flags.get("lock_streak", 0)) >= 5 or int(stats_d.get("perfect_locks", 0)) >= 5
				"sonar_echo_riddle":
					met = int(stats_d.get("sonar_pings", 0)) >= 21
				"desperation_redline":
					met = bool(flags.get("redline_kill", false))
				"hull_glyph_cipher":
					met = lore_d.size() >= 13
				"zero_cargo_deep":
					met = cur_tier >= 4 and cargo_amt == 0 and not is_docked
		if met:
			out.append(fid)
	return out


static func _has_any_armor_fitted(game_state) -> bool:
	var raw_mods: Variant = game_state.get("fitted_modules")
	if not (raw_mods is Array):
		return false
	for mid in (raw_mods as Array):
		var spec := ModuleDef.get_module(str(mid))
		if spec != null and spec.slot == "low":
			return true
	return false
