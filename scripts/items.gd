extends Node
## Item, crafting and blueprint database.

# type: resource, tool, food, drink, misc, weapon, ammo, placeable
# stack: max per inventory slot group
const ITEMS := {
	"axe": {"type": "tool", "stack": 1, "color": Color(0.55, 0.56, 0.6)},
	"knife": {"type": "tool", "stack": 1, "color": Color(0.7, 0.72, 0.75)},
	"flint": {"type": "tool", "stack": 1, "color": Color(0.3, 0.3, 0.33)},
	"spear": {"type": "weapon", "stack": 2, "color": Color(0.55, 0.42, 0.25)},
	"bow": {"type": "weapon", "stack": 1, "color": Color(0.45, 0.3, 0.16)},
	"arrow": {"type": "ammo", "stack": 30, "color": Color(0.6, 0.5, 0.3)},
	"torch": {"type": "tool", "stack": 5, "color": Color(0.9, 0.5, 0.15)},
	"rifle": {"type": "weapon", "stack": 1, "color": Color(0.2, 0.2, 0.22)},
	"rifle_ammo": {"type": "ammo", "stack": 60, "color": Color(0.75, 0.6, 0.25)},
	"log": {"type": "resource", "stack": 12, "color": Color(0.38, 0.27, 0.17)},
	"stick": {"type": "resource", "stack": 40, "color": Color(0.5, 0.38, 0.24)},
	"stone": {"type": "resource", "stack": 30, "color": Color(0.5, 0.5, 0.5)},
	"fiber": {"type": "resource", "stack": 40, "color": Color(0.5, 0.6, 0.3)},
	"rope": {"type": "resource", "stack": 20, "color": Color(0.7, 0.6, 0.4)},
	"cloth": {"type": "resource", "stack": 20, "color": Color(0.75, 0.75, 0.7)},
	"hide": {"type": "resource", "stack": 15, "color": Color(0.55, 0.4, 0.28)},
	"bone": {"type": "resource", "stack": 30, "color": Color(0.9, 0.88, 0.8)},
	"feather": {"type": "resource", "stack": 40, "color": Color(0.9, 0.9, 0.95)},
	"scrap": {"type": "resource", "stack": 30, "color": Color(0.5, 0.52, 0.55)},
	"wire": {"type": "resource", "stack": 20, "color": Color(0.8, 0.45, 0.2)},
	"battery": {"type": "resource", "stack": 6, "color": Color(0.2, 0.3, 0.5)},
	"solar_panel": {"type": "placeable", "stack": 6, "color": Color(0.1, 0.15, 0.35)},
	"raw_meat": {"type": "food", "stack": 10, "color": Color(0.7, 0.2, 0.2), "food": 8, "water": 0, "raw": true},
	"cooked_meat": {"type": "food", "stack": 10, "color": Color(0.5, 0.3, 0.15), "food": 35, "water": 0},
	"dried_meat": {"type": "food", "stack": 20, "color": Color(0.45, 0.25, 0.15), "food": 30, "water": -5},
	"berries": {"type": "food", "stack": 20, "color": Color(0.6, 0.1, 0.2), "food": 8, "water": 4},
	"mushroom": {"type": "food", "stack": 20, "color": Color(0.7, 0.6, 0.5), "food": 10, "water": 1},
	"fish": {"type": "food", "stack": 10, "color": Color(0.5, 0.6, 0.65), "food": 10, "water": 2, "raw": true},
	"cooked_fish": {"type": "food", "stack": 10, "color": Color(0.7, 0.55, 0.35), "food": 28, "water": 3},
	"canned_food": {"type": "food", "stack": 10, "color": Color(0.7, 0.7, 0.72), "food": 40, "water": 8},
	"mre": {"type": "food", "stack": 10, "color": Color(0.4, 0.42, 0.25), "food": 60, "water": 5},
	"water_bottle": {"type": "drink", "stack": 6, "color": Color(0.5, 0.7, 0.9), "water": 35},
	"waterskin": {"type": "tool", "stack": 1, "color": Color(0.5, 0.38, 0.25)},
	"energy_bar": {"type": "food", "stack": 10, "color": Color(0.8, 0.6, 0.2), "food": 22, "water": 0},
	"bandage": {"type": "medical", "stack": 10, "color": Color(0.95, 0.95, 0.95), "heal": 30},
	"medkit": {"type": "medical", "stack": 4, "color": Color(0.85, 0.15, 0.15), "heal": 80},
	"herbs": {"type": "medical", "stack": 20, "color": Color(0.3, 0.55, 0.25), "heal": 8},
	"seeds": {"type": "resource", "stack": 20, "color": Color(0.5, 0.45, 0.2)},
	"sleeping_bag": {"type": "tool", "stack": 1, "color": Color(0.25, 0.4, 0.3)},
	"fur_coat": {"type": "wearable", "stack": 1, "color": Color(0.5, 0.38, 0.26)},
	"note_plane": {"type": "note", "stack": 1, "color": Color(0.9, 0.86, 0.72)},
	"note_ship": {"type": "note", "stack": 1, "color": Color(0.9, 0.86, 0.72)},
	"note_temple": {"type": "note", "stack": 1, "color": Color(0.8, 0.75, 0.6)},
	"keycard": {"type": "misc", "stack": 1, "color": Color(0.9, 0.7, 0.1)},
	"lantern": {"type": "tool", "stack": 1, "color": Color(0.9, 0.8, 0.4)},
	"map": {"type": "map", "stack": 1, "color": Color(0.88, 0.82, 0.66)},
}

# Inventory crafting (combine on the backpack mat)
const RECIPES := [
	{"id": "rope", "out": {"rope": 1}, "in": {"fiber": 3}},
	{"id": "spear", "out": {"spear": 1}, "in": {"stick": 2}, "tool": "knife"},
	{"id": "torch", "out": {"torch": 1}, "in": {"stick": 1, "cloth": 1}},
	{"id": "torch_fiber", "out": {"torch": 1}, "in": {"stick": 1, "fiber": 3}},
	{"id": "bow", "out": {"bow": 1}, "in": {"stick": 2, "rope": 1}, "tool": "knife"},
	{"id": "arrow", "out": {"arrow": 4}, "in": {"stick": 2, "feather": 2, "stone": 1}, "tool": "knife"},
	{"id": "bone_arrow", "out": {"arrow": 4}, "in": {"stick": 2, "feather": 2, "bone": 1}, "tool": "knife"},
	{"id": "bandage", "out": {"bandage": 1}, "in": {"cloth": 1}},
	{"id": "herbal_bandage", "out": {"bandage": 2}, "in": {"cloth": 1, "herbs": 1}},
	{"id": "waterskin", "out": {"waterskin": 1}, "in": {"hide": 1, "rope": 1}, "tool": "knife"},
	{"id": "sleeping_bag", "out": {"sleeping_bag": 1}, "in": {"hide": 2, "rope": 1, "cloth": 1}, "tool": "knife"},
	{"id": "fur_coat", "out": {"fur_coat": 1}, "in": {"hide": 3, "rope": 2}, "tool": "knife"},
]

# Build book (place a ghost, then fill it with materials like a blueprint)
# cat: fire, shelter, furniture, survival, tech, defense
const BLUEPRINTS := {
	"campfire": {"cat": "fire", "cost": {"stone": 5, "stick": 6}, "size": Vector3(1.6, 0.6, 1.6)},
	"big_fire": {"cat": "fire", "cost": {"stone": 10, "log": 2, "stick": 6}, "size": Vector3(2.6, 0.8, 2.6)},
	"lean_to": {"cat": "shelter", "cost": {"log": 4, "stick": 12}, "size": Vector3(3.2, 2.4, 2.6)},
	"log_cabin": {"cat": "shelter", "cost": {"log": 36}, "size": Vector3(5.0, 3.4, 5.0)},
	"log_wall": {"cat": "shelter", "cost": {"log": 4}, "size": Vector3(4.0, 2.6, 0.5)},
	"log_floor": {"cat": "shelter", "cost": {"log": 5}, "size": Vector3(4.0, 0.5, 4.0)},
	"log_stairs": {"cat": "shelter", "cost": {"log": 4}, "size": Vector3(1.6, 2.6, 4.0)},
	"bed": {"cat": "furniture", "cost": {"log": 3, "hide": 2}, "size": Vector3(1.2, 0.6, 2.2)},
	"leaf_bed": {"cat": "furniture", "cost": {"stick": 10, "fiber": 10}, "size": Vector3(1.2, 0.35, 2.2)},
	"storage_box": {"cat": "furniture", "cost": {"stick": 8, "log": 1}, "size": Vector3(1.2, 0.8, 0.8)},
	"chair": {"cat": "furniture", "cost": {"stick": 10}, "size": Vector3(0.7, 1.1, 0.7)},
	"drying_rack": {"cat": "survival", "cost": {"stick": 8, "rope": 1}, "size": Vector3(1.8, 1.6, 0.8)},
	"rain_collector": {"cat": "survival", "cost": {"stick": 6, "hide": 1}, "size": Vector3(1.2, 1.3, 1.2)},
	"planter": {"cat": "survival", "cost": {"log": 2, "stick": 4, "seeds": 1}, "size": Vector3(2.0, 0.5, 1.0)},
	"fish_trap": {"cat": "survival", "cost": {"stick": 12, "rope": 1}, "size": Vector3(1.4, 0.7, 1.0)},
	"solar_lamp": {"cat": "tech", "cost": {"solar_panel": 1, "wire": 1, "battery": 1}, "size": Vector3(1.0, 2.2, 1.0)},
	"solar_heater": {"cat": "tech", "cost": {"solar_panel": 2, "wire": 2, "battery": 1, "scrap": 3}, "size": Vector3(1.0, 1.2, 1.0)},
	"spike_wall": {"cat": "defense", "cost": {"log": 3, "stick": 6}, "size": Vector3(4.0, 2.0, 1.0)},
	"alarm": {"cat": "defense", "cost": {"stick": 4, "rope": 2, "bone": 4}, "size": Vector3(2.0, 1.0, 0.3)},
}

const BUILD_CATEGORIES := ["fire", "shelter", "furniture", "survival", "tech", "defense"]

func info(id: String) -> Dictionary:
	return ITEMS.get(id, {"type": "misc", "stack": 99, "color": Color.WHITE})

func stack_of(id: String) -> int:
	return int(info(id).get("stack", 99))
