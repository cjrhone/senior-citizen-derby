class_name ItemCatalog
extends RefCounted
## Power-ups handed out by the pill organiser boxes. What each one does
## lives in ItemEffects (scripts/items/item_effects.gd).

const ITEMS := [
	{"id": "dentures", "name": "Dentures", "icon": "res://assets/ui/items/dentures.png",
		"info": "Homing chompers: latch onto the racer ahead like the dog."},
	{"id": "painkillers", "name": "Painkillers", "icon": "res://assets/ui/items/painkillers.png",
		"info": "Shield that soaks up the next hit."},
	{"id": "chainsaw_cane", "name": "Chainsaw Cane", "icon": "res://assets/ui/items/chainsaw_cane.png",
		"info": "30 s of long reach, and every hit cuts a limb off."},
	{"id": "prosthetic", "name": "Prosthetic Limb", "icon": "res://assets/ui/items/prosthetic.png",
		"info": "Replaces every missing limb instantly. Got them all? Lob it at the nearest racer."},
	{"id": "nitro", "name": "Nitro Tank", "icon": "res://assets/ui/items/nitro.png",
		"info": "A 3-second rocket boost."},
]


static func random_id() -> String:
	return ITEMS.pick_random()["id"]


static func get_item(id: String) -> Dictionary:
	for it in ITEMS:
		if it["id"] == id:
			return it
	return {}


static func icon(id: String) -> Texture2D:
	var it := get_item(id)
	return load(it["icon"]) if not it.is_empty() else null
