class_name DialogueData
extends RefCounted

# All natural, character-distinct voice & dialogue scripts across all 7 nights.
# Each entry maps to assets/audio/voices/<id>.wav

const VOICEMAILS := {
	1: [
		{
			"id": "vm_n1_1",
			"speaker": "ROY (VOICEMAIL)",
			"text": "Hey, it's Roy. First night, right? Keep it simple—cars pull up, pump 'em, ring 'em up at the register. Mop's in the back room if somebody tracks mud in, stock boxes too.",
			"duration": 9.8
		},
		{
			"id": "vm_n1_2",
			"speaker": "ROY (VOICEMAIL)",
			"text": "Oh, and if you hear rattling out by the dumpster, it's just raccoons. Last kid quit over a damn raccoon. Don't be that kid. Shift wraps at six, see ya.",
			"duration": 8.6
		}
	],
	2: [
		{
			"id": "vm_n2_1",
			"speaker": "ROY (VOICEMAIL)",
			"text": "Roy again. Forgot to mention—the breaker panel out on the back wall's got a bad relay. Drink cooler kicks on, whole station drops out.",
			"duration": 7.8
		},
		{
			"id": "vm_n2_2",
			"speaker": "ROY (VOICEMAIL)",
			"text": "Flashlight's right by your hip—press F. Go flip the main breaker back up and you're golden. Just don't leave the back door propped open, moths are brutal this week.",
			"duration": 9.0
		}
	],
	3: [
		{
			"id": "vm_n3_1",
			"speaker": "ROY (VOICEMAIL)",
			"text": "Hey. Somebody beat the hell out of the metal dumpster lid last night. Deep gouges right through the steel, like they took a pickaxe to it. Probably local kids screwing around.",
			"duration": 9.5
		},
		{
			"id": "vm_n3_2",
			"speaker": "ROY (VOICEMAIL)",
			"text": "Keep an eye on the security monitor behind the counter, alright? And restock the drinks and motor oil when things slow down. Later.",
			"duration": 7.4
		}
	],
	4: [
		{
			"id": "vm_n4_1",
			"speaker": "ROY (VOICEMAIL)",
			"text": "Uh... hey. Don't freak out, alright, just—game warden stopped by town this morning. Found two gutted deer hung ten feet up in the pines off Mile 44.",
			"duration": 9.2
		},
		{
			"id": "vm_n4_2",
			"speaker": "ROY (VOICEMAIL)",
			"text": "Sick crap. Probably some psycho poacher with a winch. Just... keep the back steel door shut and use the front deadbolt if anybody gives you weird vibes.",
			"duration": 8.4
		}
	],
	5: [
		{
			"id": "vm_n5_1",
			"speaker": "ROY (VOICEMAIL)",
			"text": "Hey, you there? Sheriff's office called me around noon. They found old Hank's pickup idling out by the shoulder with nobody in it. Door wide open.",
			"duration": 8.5
		},
		{
			"id": "vm_n5_2",
			"speaker": "ROY (VOICEMAIL)",
			"text": "Look, I'm stuck up at my sister's till Monday... Deputy Miller's gonna swing by tonight. Keep your head down. And if anything knocks on that back door after two? Don't open it.",
			"duration": 9.8
		}
	],
	6: [
		{
			"id": "vm_n6_1",
			"speaker": "ROY (VOICEMAIL)",
			"text": "Alright, listen to me—forget the damn shelves tonight if you gotta. Whatever's out off Route 9 ain't no bear, I don't care what Miller says.",
			"duration": 8.0
		},
		{
			"id": "vm_n6_2",
			"speaker": "ROY (VOICEMAIL)",
			"text": "Look behind the counter beside the register—grey metal lockbox. Key's taped right on the lip. My old twelve-gauge and the marine flare gun are in there. Keep 'em loaded.",
			"duration": 9.4
		}
	],
	7: [
		{
			"id": "vm_n7_1",
			"speaker": "PHONE LINE",
			"text": "[Dead static... wet rattling breath over the receiver... click.]",
			"duration": 4.2
		}
	]
}

# Customer dialogue trees keyed by customer_id
const CUSTOMERS := {
	"n1_dale": {
		"name": "DALE (TRUCKER)",
		"intro": [
			{
				"id": "n1_dale_1",
				"speaker": "DALE",
				"text": "Pump one. Thirty bucks regular, and toss me a pack of reds and some jerky if you got 'em.",
				"duration": 5.5
			}
		],
		"choices_after_service": [
			{"label": "Rough haul tonight?", "branch": "lore"},
			{"label": "Here's your change. Drive safe.", "branch": "lore"}
		],
		"lore": [
			{
				"id": "n1_dale_2",
				"speaker": "DALE",
				"text": "Rough stretch out on Nine, yeah... clipped a huge buck two miles back by Mile 44. Thing musta weighed four hundred pounds.",
				"duration": 7.5
			},
			{
				"id": "n1_dale_3",
				"speaker": "DALE",
				"text": "Didn't even roll, man. Just... stood straight up on its back legs and walked slow right into the timber. Gotta get some sleep, I'm startin' to see shit. Take it easy.",
				"duration": 9.2
			}
		]
	},
	"n1_hank": {
		"name": "HANK (LOCAL)",
		"intro": [
			{
				"id": "n1_hank_1",
				"speaker": "HANK",
				"text": "Eyyy... hey bud. Gimme two of them, uh... tall blue cans. Yeah, the cheap ones. Hey, don't give me that look, alright?",
				"duration": 7.8
			},
			{
				"id": "n1_hank_2",
				"speaker": "HANK",
				"text": "My truck's right there, I live— I live like two bends down. Easy drive. Ex-wife took the good dog, least I got my beer... oh crap, tracked mud on your nice floor. Ring me up, pal.",
				"duration": 10.6
			}
		],
		"choices_after_service": [
			{"label": "You sure you're alright to drive, Hank?", "branch": "lore"},
			{"label": "Keep it steady out there.", "branch": "lore"}
		],
		"lore": [
			{
				"id": "n1_hank_3",
				"speaker": "HANK",
				"text": "Pshhh, I've drove Route Nine blindfolded since eighty-eight! Keep the change, kid. See ya Thursday.",
				"duration": 6.4
			}
		]
	},
	"n1_brenda": {
		"name": "BRENDA (DINER WAITRESS)",
		"intro": [
			{
				"id": "n1_brenda_1",
				"speaker": "BRENDA",
				"text": "Hey hon, just a large black coffee and a pack of gum. Just closed down the diner off exit twelve—feet are killin' me.",
				"duration": 6.8
			}
		],
		"choices_after_service": [
			{"label": "Busy night at the diner?", "branch": "lore"},
			{"label": "Any advice for my first graveyard shift?", "branch": "lore"}
		],
		"lore": [
			{
				"id": "n1_brenda_2",
				"speaker": "BRENDA",
				"text": "Dead slow, same as out here. Just watch the treeline when you take trash out back, okay? Stray dogs and big bucks wander right up to the dumpster light. Night, hon.",
				"duration": 8.6
			}
		]
	},
	"n2_gus": {
		"name": "GUS (TOW DRIVER)",
		"intro": [
			{
				"id": "n2_gus_1",
				"speaker": "GUS",
				"text": "Forty bucks on pump one, kid, and grab me a quart of ten-thirty motor oil. Rig's burnin' oil like crazy tonight.",
				"duration": 6.8
			}
		],
		"choices_after_service": [
			{"label": "Long haul on Route 9?", "branch": "lore"},
			{"label": "Hear anything strange near Mile 44?", "branch": "lore"}
		],
		"lore": [
			{
				"id": "n2_gus_2",
				"speaker": "GUS",
				"text": "Just dragged an empty Chevy out of the ditch past Mile 44. Windshield caved in from the top—like something stood over the hood and slammed down on it. Driver wasn't nowhere to be found. Watch your back out by the generator shed.",
				"duration": 10.6
			}
		]
	},
	"n3_trevor": {
		"name": "TREVOR (COURIER)",
		"intro": [
			{
				"id": "n3_trevor_1",
				"speaker": "TREVOR",
				"text": "Yo, twenty-five on pump two and two energy drinks. Behind schedule by forty minutes and this fog is thick as soup.",
				"duration": 6.5
			}
		],
		"choices_after_service": [
			{"label": "See anything weird on the shoulder?", "branch": "lore"},
			{"label": "Drive safe out there.", "branch": "lore"}
		],
		"lore": [
			{
				"id": "n3_trevor_2",
				"speaker": "TREVOR",
				"text": "Could've sworn I saw a guy on stilts standing under the Mile 44 signpost half a mile back. Tall, skinny, weird branchy shadow round his head. Probably just a dead pine, right? Catch ya later.",
				"duration": 9.2
			}
		]
	},
	"n4_sam": {
		"name": "SAM (RATTLED HIKER)",
		"intro": [
			{
				"id": "n4_sam_1",
				"speaker": "SAM",
				"text": "Hey—do you have bottled water and batteries? My headlamp died on the Pine Ridge trail and I practically sprinted the last mile to your lights.",
				"duration": 7.6
			}
		],
		"choices_after_service": [
			{"label": "Why were you sprinting out of the woods?", "branch": "lore"},
			{"label": "Catch your breath. What's out there?", "branch": "lore"}
		],
		"lore": [
			{
				"id": "n4_sam_2",
				"speaker": "SAM",
				"text": "Something paced me through the brush for twenty minutes. Two heavy steps, then a scrape—like dry bone dragging over barbed wire. Every time I stopped, it stopped. Don't go near the generator shed alone tonight.",
				"duration": 10.2
			}
		]
	},
	"n2_carla": {
		"name": "CARLA (ER NURSE)",
		"intro": [
			{
				"id": "n2_carla_1",
				"speaker": "CARLA",
				"text": "Hey, sorry—just twenty on pump two and one of those awful green energy drinks. Twelve-hour shift at county ER, my feet are completely dead.",
				"duration": 8.0
			}
		],
		"choices_after_service": [
			{"label": "Long night at the hospital?", "branch": "lore"},
			{"label": "Ever see anything weird on Route 9?", "branch": "lore"}
		],
		"lore": [
			{
				"id": "n2_carla_2",
				"speaker": "CARLA",
				"text": "Quiet tonight, thank God. Last October though? We had a bow-hunter stagger in with parallel puncture holes right across his ribs—like rusty pitchfork tines.",
				"duration": 8.6
			},
			{
				"id": "n2_carla_3",
				"speaker": "CARLA",
				"text": "Guy was sobbing, swearing 'Old Rack'—some freak buck taller than his pickup with barbed wire knotted round its antlers—walked right up to his tree stand. Wild what shock does... stay safe out here.",
				"duration": 10.8
			}
		]
	},
	"n2_kyle": {
		"name": "KYLE (LATE NIGHT)",
		"intro": [
			{
				"id": "n2_kyle_1",
				"speaker": "KYLE",
				"text": "Yo, what's up man. Just grabbin' chips and a cold soda, we're totally baked—uh, I mean tired. Long drive back from the lake.",
				"duration": 7.2
			}
		],
		"choices_after_service": [
			{"label": "Everything okay out front?", "branch": "lore"},
			{"label": "Hear anything out by the woods?", "branch": "lore"}
		],
		"lore": [
			{
				"id": "n2_kyle_2",
				"speaker": "KYLE",
				"text": "Dude, did you see those crazy gouges on your dumpster and the mud prints by pump two? My older brother swears Old Rack leaves dead crows and junk stacked neat behind the Mile 44 sign.",
				"duration": 9.8
			},
			{
				"id": "n2_kyle_3",
				"speaker": "KYLE",
				"text": "Like... trophies or whatever. Creeps me the hell out, man. You couldn't pay me enough to work graveyard out here. Later!",
				"duration": 6.8
			}
		]
	},
	"n3_marcus": {
		"name": "MARCUS (SHAKEN DRIVER)",
		"intro": [
			{
				"id": "n3_marcus_1",
				"speaker": "MARCUS",
				"text": "Thirty on pump one—hurry, please, just pump it! And gimme whatever smokes are cheapest, my hands are shaking too bad to even light 'em.",
				"duration": 7.6
			}
		],
		"choices_after_service": [
			{"label": "Wait—what's smeared all over your front bumper?", "branch": "lore"},
			{"label": "Whoa, slow down. What happened out there?", "branch": "lore"}
		],
		"lore": [
			{
				"id": "n3_marcus_2",
				"speaker": "MARCUS",
				"text": "Something— something jumped out at my fender back by the mile marker! Gray matted fur all over my grille! I didn't stop, I floored it, man!",
				"duration": 8.0
			},
			{
				"id": "n3_marcus_3",
				"speaker": "MARCUS",
				"text": "I swear to God, it ran RIGHT NEXT to my passenger door at fifty-five! Upright! Pale yellow eyes like busted headlights, antlers scraping my mirror! Lock your doors tonight, man, I'm gone!",
				"duration": 10.6
			}
		]
	},
	"n4_hank": {
		"name": "HANK (HAMMERED)",
		"intro": [
			{
				"id": "n4_hank_1",
				"speaker": "HANK",
				"text": "Open up— oh, it's open. Heyyy, night-shift kid! Two tallboys—nah, make it three. Bartender cut me off, buncha nervous nellies tonight.",
				"duration": 8.4
			},
			{
				"id": "n4_hank_2",
				"speaker": "HANK",
				"text": "Whole town's yappin' 'bout some 'big tall deer' draggin' carcasses off Mile 44. Scared pussies! I got my deer rifle right behind the seat, I'll mount that overgrown venison myself!",
				"duration": 9.8
			}
		],
		"choices_after_service": [
			{"label": "Hank, seriously, just go straight home.", "branch": "lore"},
			{"label": "Don't go wandering behind the station.", "branch": "lore"}
		],
		"lore": [
			{
				"id": "n4_hank_3",
				"speaker": "HANK",
				"text": "Yeah, yeah, mom—watch me! I'm drivin' straight down Mile 44 right now, I'll show that overgrown buck who owns Route Nine!",
				"duration": 7.4
			}
		]
	},
	"n5_miller": {
		"name": "DEPUTY MILLER",
		"intro": [
			{
				"id": "n5_miller_1",
				"speaker": "DEPUTY MILLER",
				"text": "Evenin'. Black coffee, large, if the pot ain't burnt. We had Hank's Ford towed off the shoulder this afternoon—keys still in the ignition. He tell you where he was headed last night?",
				"duration": 9.6
			}
		],
		"choices_after_service": [
			{"label": "He went behind the dumpster... I only found his cap and blood.", "branch": "lore"},
			{"label": "There's something tall walking around those pines, Deputy.", "branch": "lore"}
		],
		"lore": [
			{
				"id": "n5_miller_2",
				"speaker": "DEPUTY MILLER",
				"text": "Uh-huh. Figures. Official report's probably a sick bull elk or a big cougar wanderin' off the ridge. Folks out here love scary stories.",
				"duration": 8.2
			},
			{
				"id": "n5_miller_3",
				"speaker": "DEPUTY MILLER",
				"text": "That said... kid, you keep that back steel door bolted after two. Hear knocking, hear somebody yelling your name out back? Don't open it. Just stay inside till daylight.",
				"duration": 9.4
			}
		]
	},
	"n5_elena": {
		"name": "ELENA (ROAD TRIPPER)",
		"intro": [
			{
				"id": "n5_elena_1",
				"speaker": "ELENA",
				"text": "Hi—sorry, could you fill me up? Twenty-five on pump one. Is it always this... dead quiet out here? Not even crickets.",
				"duration": 7.2
			}
		],
		"panic": [
			{
				"id": "n5_elena_2",
				"speaker": "ELENA",
				"text": "Wait— stop pumping! Look across the highway by the pines! What the hell IS that?! It's standing on two legs! Forget the change, I'm getting out of here!",
				"duration": 8.6
			}
		]
	},
	"n6_caleb": {
		"name": "OLD MAN CALEB",
		"intro": [
			{
				"id": "n6_caleb_1",
				"speaker": "CALEB",
				"text": "Evening, clerk. No car. Just walking the shoulder. Sell me a box of wooden matches?",
				"duration": 6.4
			}
		],
		"choices_after_service": [
			{"label": "You shouldn't be out walking Route 9 alone.", "branch": "lore"},
			{"label": "Here's your matches. Anything else?", "branch": "lore"}
		],
		"lore": [
			{
				"id": "n6_caleb_2",
				"speaker": "CALEB",
				"text": "Mmm. Good. You hear how your ceiling tubes buzz right before the breaker pops? It hears that too. Likes warm glass. Likes spilled oil and old copper.",
				"duration": 9.4
			},
			{
				"id": "n6_caleb_3",
				"speaker": "CALEB",
				"text": "Tonight it's just testing your locks... checking which way the hinges swing. Tomorrow night, boy? It ain't gonna wait for the lights to go out.",
				"duration": 8.8
			}
		]
	}
}

# Inspectable leftovers / evidence across nights
const EVIDENCE := {
	"n2_antler_scrapes": {
		"title": "GOUGED DUMPSTER & VELVET SCRAPS",
		"body": "Three deep parallel grooves carved straight through painted steel—nearly eight feet off the ground. Clumps of bloody, peeling antler velvet and coarse gray hair cling to the rusted edge. No raccoon did this."
	},
	"n3_trophy_pile": {
		"title": "STACKED ROADSIDE 'TROPHIES'",
		"body": "Piled neatly right beside the back door: torn strips of a flannel work jacket, two smashed orange Mile-44 highway reflectors, and three dead crows arranged in a tight circle. Someone—or something—left this while you were inside."
	},
	"n4_hanks_cap": {
		"title": "HANK'S TORN FLANNEL CAP",
		"body": "Hank's red cap lies soaked in dark mud behind the dumpster beside a punctured tallboy beer can. Deep cloven hoofprints—spaced like a tall human's running stride—drag straight into the pine treeline."
	},
	"n5_blood_window": {
		"title": "BACK STORAGE WINDOW",
		"body": "Thick crimson streaks run down the outside of the frosted glass. Pressed faintly in the condensation is the long narrow silhouette of an antler tine."
	},
	"n6_wire_antler": {
		"title": "BARBED WIRE & BROKEN ANTLER TIP",
		"body": "Left dead center on the welcome mat after the siege: a snapped pale bone tine wrapped tightly in rusted fence wire and dried blood. It knows you're still in here."
	}
}

# Highway 9 CB Trucker Radio & County Dispatch Broadcasts (played on Countertop Radio!)
const CB_BROADCASTS := {
	1: [
		{
			"id": "cb_n1",
			"speaker": "CB RADIO CH. 19 (TRUCKER)",
			"text": "Breaker one-nine, southbound past Mile 46... anybody near Roy's Gas? State troopers just hauled a shredded buck off the guardrail. Huge rack on it—weird part is rusted fence wire was twisted tight round the antlers. Keep your brights on, over.",
			"duration": 11.2
		}
	],
	2: [
		{
			"id": "cb_n2",
			"speaker": "CB RADIO CH. 19 (TRUCKER)",
			"text": "Any rig running Route Nine near Mile 44? Keep your cab doors locked if you pull off. Something big just stepped clean over a four-foot ditch by the pine line—swear to God it stood nine feet tall in my mirrors. Over.",
			"duration": 10.6
		}
	],
	3: [
		{
			"id": "cb_n3",
			"speaker": "CB RADIO CH. 19 (TRUCKER)",
			"text": "Breaker, breaker, Mile 44! Some pickup just blew past me doing eighty with a busted headlight—driver screaming something ran right next to his door in the fog. Do NOT stop on the shoulder out there tonight, boys. Over.",
			"duration": 10.4
		}
	],
	5: [
		{
			"id": "cb_n5",
			"speaker": "COUNTY DISPATCH (CB CH. 19)",
			"text": "County dispatch to all Route Nine units, Mile 44... multiple motorists reporting a tall upright animal pacing cars near the gas canopy. Keep clear of the timberline until daylight. Over.",
			"duration": 9.8
		}
	]
}

# Night intro titles & atmospheric subtitles
const NIGHT_META := {
	1: {"day": "MONDAY",    "title": "NIGHT 1 — FIRST SHIFT",       "hint": "Listen to Roy's voicemail, pump gas, stock shelves, mop up, and finish your shift."},
	2: {"day": "TUESDAY",   "title": "NIGHT 2 — DEAD CIRCUITS",     "hint": "Breaker's acting up. Keep your flashlight ready (F) and check outside."},
	3: {"day": "WEDNESDAY", "title": "NIGHT 3 — HIT & RUN",         "hint": "Watch the CCTV monitor behind the counter. Keep the store stocked."},
	4: {"day": "THURSDAY",  "title": "NIGHT 4 — LAST CALL",         "hint": "Keep an eye on the back alley and CAM 04 (Tree Line)."},
	5: {"day": "FRIDAY",    "title": "NIGHT 5 — OUT IN THE FOG",    "hint": "Stay sharp when pumping outside. Hold SHIFT to focus or sprint."},
	6: {"day": "SATURDAY",  "title": "NIGHT 6 — TESTING THE GLASS", "hint": "Lock the front door if trouble comes. Check Roy's lockbox under the counter."},
	7: {"day": "SUNDAY",    "title": "NIGHT 7 — THE FINAL SHIFT",   "hint": "Grab the Shotgun (1) & Flare Gun (2). Use fuel puddles + flares and survive until 06:00 AM!"}
}
