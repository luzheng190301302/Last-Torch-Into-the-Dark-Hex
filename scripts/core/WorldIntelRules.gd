extends RefCounted
## WorldIntelRules - normalize and update player-known world intelligence.

const BUCKET_EXTRA_DUNGEONS := "known_extra_dungeons"
const BUCKET_HAZARDS := "hazards"
const BUCKET_RUMORS := "rumors"
const BUCKET_POI_MARKERS := "poi_markers"

static func create_default_world_intel_state() -> Dictionary:
	return {
		BUCKET_EXTRA_DUNGEONS: [],
		BUCKET_HAZARDS: [],
		BUCKET_RUMORS: [],
		BUCKET_POI_MARKERS: [],
	}

static func normalize_world_intel_state(world_intel: Dictionary) -> Dictionary:
	var normalized = create_default_world_intel_state()
	if world_intel.is_empty():
		return normalized
	for key in normalized.keys():
		normalized[key] = world_intel.get(key, []).duplicate(true)
	return normalized

static func upsert_entry(world_intel: Dictionary, bucket: String, entry: Dictionary, id_key: String = "id") -> Dictionary:
	var updated = normalize_world_intel_state(world_intel)
	var entries: Array = updated.get(bucket, []).duplicate(true)
	var replaced = false
	var entry_id = str(entry.get(id_key, ""))
	if entry_id != "":
		for i in range(entries.size()):
			if str(entries[i].get(id_key, "")) == entry_id:
				entries[i] = entry.duplicate(true)
				replaced = true
				break
	if not replaced:
		entries.append(entry.duplicate(true))
	updated[bucket] = entries
	return updated

static func append_entry(world_intel: Dictionary, bucket: String, entry: Dictionary) -> Dictionary:
	var updated = normalize_world_intel_state(world_intel)
	var entries: Array = updated.get(bucket, []).duplicate(true)
	entries.append(entry.duplicate(true))
	updated[bucket] = entries
	return updated
