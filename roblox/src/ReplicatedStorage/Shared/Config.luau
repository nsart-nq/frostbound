--!strict
-- Items, recipes, blueprints and texts (German) for Frostbound – Roblox Edition.

local Config = {}

export type ItemDef = { name: string, kind: string, stack: number, color: Color3, food: number?, water: number?, heal: number?, raw: boolean? }

local function item(name: string, kind: string, stack: number, color: Color3, extra: { [string]: any }?): ItemDef
	local d: any = { name = name, kind = kind, stack = stack, color = color }
	if extra then
		for k, v in extra do
			d[k] = v
		end
	end
	return d :: ItemDef
end

Config.Items = {
	axe = item("Axt", "tool", 1, Color3.fromRGB(140, 143, 150)),
	knife = item("Messer", "tool", 1, Color3.fromRGB(180, 184, 190)),
	flint = item("Feuerstein", "tool", 1, Color3.fromRGB(76, 76, 84)),
	spear = item("Speer", "tool", 1, Color3.fromRGB(140, 107, 64)),
	torch = item("Fackel", "tool", 5, Color3.fromRGB(230, 128, 40)),
	rifle = item("Scharfschützengewehr", "tool", 1, Color3.fromRGB(70, 74, 66)),
	ammo = item("Patronen", "resource", 40, Color3.fromRGB(204, 170, 90)),
	log = item("Baumstamm", "resource", 12, Color3.fromRGB(97, 69, 43)),
	stick = item("Stock", "resource", 40, Color3.fromRGB(128, 97, 61)),
	stone = item("Stein", "resource", 30, Color3.fromRGB(128, 128, 128)),
	fiber = item("Pflanzenfaser", "resource", 40, Color3.fromRGB(128, 153, 77)),
	rope = item("Seil", "resource", 20, Color3.fromRGB(179, 153, 102)),
	cloth = item("Stoff", "resource", 20, Color3.fromRGB(191, 191, 179)),
	hide = item("Fell", "resource", 15, Color3.fromRGB(140, 102, 71)),
	bone = item("Knochen", "resource", 30, Color3.fromRGB(230, 224, 204)),
	feather = item("Feder", "resource", 40, Color3.fromRGB(230, 230, 242)),
	scrap = item("Altmetall", "resource", 30, Color3.fromRGB(128, 133, 140)),
	wire = item("Kabel", "resource", 20, Color3.fromRGB(204, 115, 51)),
	battery = item("Akku", "resource", 6, Color3.fromRGB(51, 77, 128)),
	solar_panel = item("Solarpanel", "resource", 6, Color3.fromRGB(26, 38, 90)),
	raw_meat = item("Rohes Fleisch", "food", 10, Color3.fromRGB(179, 51, 51), { food = 8, water = 0, raw = true }),
	cooked_meat = item("Gebratenes Fleisch", "food", 10, Color3.fromRGB(128, 77, 38), { food = 35, water = 0 }),
	berries = item("Beeren", "food", 20, Color3.fromRGB(153, 26, 51), { food = 8, water = 4 }),
	mushroom = item("Pilz", "food", 20, Color3.fromRGB(179, 153, 128), { food = 10, water = 1 }),
	canned_food = item("Konserve", "food", 10, Color3.fromRGB(179, 179, 184), { food = 40, water = 8 }),
	mre = item("Militärration", "food", 10, Color3.fromRGB(102, 107, 64), { food = 60, water = 5 }),
	energy_bar = item("Energieriegel", "food", 10, Color3.fromRGB(204, 153, 51), { food = 22, water = 0 }),
	water_bottle = item("Wasserflasche", "drink", 6, Color3.fromRGB(128, 179, 230), { water = 35 }),
	bandage = item("Verband", "medical", 10, Color3.fromRGB(242, 242, 242), { heal = 30 }),
	medkit = item("Erste-Hilfe-Kasten", "medical", 4, Color3.fromRGB(217, 38, 38), { heal = 80 }),
	herbs = item("Heilkräuter", "medical", 20, Color3.fromRGB(77, 140, 64), { heal = 8 }),
	seeds = item("Samen", "resource", 20, Color3.fromRGB(128, 115, 51)),
	sleeping_bag = item("Schlafsack", "special", 1, Color3.fromRGB(64, 102, 77)),
	fur_coat = item("Fellmantel", "wear", 1, Color3.fromRGB(128, 97, 66)),
	map = item("Inselkarte", "special", 1, Color3.fromRGB(224, 209, 168)),
	note_ship = item("Logbuch des Kapitäns", "note", 1, Color3.fromRGB(230, 219, 184)),
	note_plane = item("Notiz des Piloten", "note", 1, Color3.fromRGB(230, 219, 184)),
	note_temple = item("Alte Schriftrolle", "note", 1, Color3.fromRGB(204, 191, 153)),
}

Config.ToolOrder = { "axe", "knife", "flint", "spear", "torch", "rifle" }

export type Recipe = { id: string, out: { [string]: number }, inp: { [string]: number }, tool: string? }
Config.Recipes = {
	{ id = "rope", out = { rope = 1 }, inp = { fiber = 3 } },
	{ id = "spear", out = { spear = 1 }, inp = { stick = 2 }, tool = "knife" },
	{ id = "torch", out = { torch = 1 }, inp = { stick = 1, cloth = 1 } },
	{ id = "torch2", out = { torch = 1 }, inp = { stick = 1, fiber = 3 } },
	{ id = "bandage", out = { bandage = 1 }, inp = { cloth = 1 } },
	{ id = "bandage2", out = { bandage = 2 }, inp = { cloth = 1, herbs = 1 } },
	{ id = "sleeping_bag", out = { sleeping_bag = 1 }, inp = { hide = 2, rope = 1, cloth = 1 }, tool = "knife" },
	{ id = "fur_coat", out = { fur_coat = 1 }, inp = { hide = 3, rope = 2 }, tool = "knife" },
} :: { Recipe }

-- order of the entries in the build book
Config.BlueprintOrder = { "campfire", "big_fire", "lean_to", "log_cabin", "log_floor", "log_wall", "bed", "leaf_bed", "storage_box", "chair", "drying_rack", "rain_collector", "solar_lamp", "spike_wall" }

export type Blueprint = { name: string, cat: string, cost: { [string]: number }, desc: string, size: Vector3 }
Config.BuildCategories = { "fire", "shelter", "furniture", "survival", "tech", "defense" }
Config.CategoryNames = { fire = "Feuer", shelter = "Unterkunft", furniture = "Möbel", survival = "Überleben", tech = "Technik", defense = "Verteidigung" }
Config.CategoryColors = {
	fire = Color3.fromRGB(184, 61, 36), shelter = Color3.fromRGB(82, 117, 71), furniture = Color3.fromRGB(140, 97, 56),
	survival = Color3.fromRGB(66, 107, 148), tech = Color3.fromRGB(115, 120, 133), defense = Color3.fromRGB(122, 46, 61),
}
Config.Blueprints = {
	campfire = { name = "Lagerfeuer", cat = "fire", cost = { stone = 5, stick = 6 }, desc = "Wärme, Licht, kochen. Mit dem Feuerstein anzünden.", size = Vector3.new(4, 2, 4) },
	big_fire = { name = "Großes Feuer", cat = "fire", cost = { stone = 10, log = 2, stick = 6 }, desc = "Wärmt eine ganze Basis.", size = Vector3.new(6, 2, 6) },
	lean_to = { name = "Unterstand", cat = "shelter", cost = { log = 4, stick = 12 }, desc = "Schutz vor Regen. Hält trocken.", size = Vector3.new(9, 7, 8) },
	log_cabin = { name = "Blockhütte", cat = "shelter", cost = { log = 30 }, desc = "Eine echte Hütte. Wärmer und sicherer.", size = Vector3.new(16, 11, 16) },
	log_wall = { name = "Stammwand", cat = "shelter", cost = { log = 4 }, desc = "Für eigene Bauten.", size = Vector3.new(12, 8, 1.5) },
	log_floor = { name = "Stammboden", cat = "shelter", cost = { log = 5 }, desc = "Fundament für eigene Bauten.", size = Vector3.new(12, 1.5, 12) },
	bed = { name = "Bett", cat = "furniture", cost = { log = 3, hide = 2 }, desc = "Hier speicherst du in deiner Basis.", size = Vector3.new(4, 2, 7) },
	leaf_bed = { name = "Laubbett", cat = "furniture", cost = { stick = 10, fiber = 10 }, desc = "Einfaches Bett zum Speichern.", size = Vector3.new(4, 1, 7) },
	storage_box = { name = "Vorratskiste", cat = "furniture", cost = { stick = 8, log = 1 }, desc = "Lagert Vorräte.", size = Vector3.new(4, 3, 3) },
	chair = { name = "Stuhl", cat = "furniture", cost = { stick = 10 }, desc = "Gemütlich.", size = Vector3.new(2.5, 4, 2.5) },
	drying_rack = { name = "Trockengestell", cat = "survival", cost = { stick = 8, rope = 1 }, desc = "Trocknet Fleisch, macht es haltbar.", size = Vector3.new(6, 5, 3) },
	rain_collector = { name = "Regensammler", cat = "survival", cost = { stick = 6, hide = 1 }, desc = "Sammelt Trinkwasser bei Regen.", size = Vector3.new(4, 4, 4) },
	solar_lamp = { name = "Solarlampe", cat = "tech", cost = { solar_panel = 1, wire = 1, battery = 1 }, desc = "Licht in der Nacht. Braucht ein Solarpanel vom Schiff.", size = Vector3.new(3, 7, 3) },
	spike_wall = { name = "Palisade", cat = "defense", cost = { log = 3, stick = 6 }, desc = "Hält Kreaturen fern.", size = Vector3.new(12, 7, 3) },
} :: { [string]: Blueprint }

Config.Texts = {
	intro = {
		"Oktober. Golf von Alaska.\nDas Forschungsschiff MV KESTREL kämpft seit zwei Tagen gegen den Sturm.",
		"Um 03:12 Uhr reißt ein Felsen den Rumpf auf.\nDie Crew geht in die Rettungsboote. Du nicht mehr rechtzeitig.",
		"Die Wellen werfen dich an eine Küste, die auf keiner Karte steht.",
		"Du hast eine Axt, ein Messer und einen Feuerstein.\nAlles andere musst du dir selbst bauen.",
	},
	goal = "Überlebe. Durchsuche das Schiffswrack, bau dir eine Unterkunft und finde einen Weg von der Insel.",
	tip = "Tipp: [Tab] Rucksack · [B] Baubuch · [M] Karte · [E] Benutzen · [F] Essen · [Shift] Sprinten · Gewehr: [Rechtsklick]/[Z] Zielfernrohr",
	notes = {
		note_ship = "LOGBUCH · MV KESTREL\n\n14. Okt. – Sturm aus Nordwest, Windstärke 10. Funk ausgefallen.\n\n15. Okt. – Auf dem Radar ist eine Insel, die es nicht geben dürfte. Der Steuermann sieht nachts grüne Lichter am Berg.\n\nDie Solarpanels auf dem Dach versorgen noch die Notbeleuchtung. Nimm sie mit.\n\n– Kpt. R. Lindqvist",
		note_plane = "An wen auch immer,\n\nwir sollten Vorräte zur alten Station K-7 bringen, tief im Berg. Der Sturm hat uns runtergeholt.\n\nDer Eingang ist eine Höhle an der Südflanke. Im Hangar steht noch die alte Maschine. Damit kommt man bis Port Halvard.\n\nTÜRCODE: %s\n\nUnd halte dich von den Wesen aus dem Tempel fern. Sie kommen nachts.\n\n– M. Okafor, Pilot",
		note_temple = "„Die Wächter schlafen im Berg, solange das Feuer brennt.\nWer den Berg öffnet, weckt sie.“\n\nDarunter in Bleistift: „Sie sind umgezogen. Ihr Lager liegt jetzt im Westwald. – E.“",
	},
	ending = "GERETTET\n\nNach %d Tagen auf der Insel landest du in Port Halvard.",
}

-- Optional: Roblox sound asset IDs (upload the CC0 sounds from assets/audio in the
-- Creator Dashboard and paste the IDs here, e.g. "rbxassetid://123456").
Config.Sounds = {
	chop = "", tree_fall = "", pickup = "", build = "", fire = "", wind = "", ocean = "", shot = "", music_discovery = "", music_combat = "",
}

return Config
