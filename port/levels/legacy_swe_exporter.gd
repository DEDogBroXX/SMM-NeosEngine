class_name LegacySweExporter
extends RefCounted
## Writes the authenticated legacy .swe envelope understood by SMM:WE and LegacySweImporter.

const EXTENSION: String = ".swe"


static func encode(document: Dictionary, key: String) -> PackedByteArray:
	var sections: Dictionary = LegacyLevelData.to_sections(document)
	var payload: String = Marshalls.utf8_to_base64(JSON.stringify(_shorten(sections)))
	var mac: PackedByteArray = Crypto.new().hmac_digest(
		HashingContext.HASH_SHA1, key.to_utf8_buffer(), payload.to_utf8_buffer()
	)
	var bytes: PackedByteArray = (payload + mac.hex_encode()).to_utf8_buffer()
	bytes.append(0)
	return bytes


static func write(path: String, document: Dictionary, key: String) -> String:
	var bytes: PackedByteArray = encode(document, key)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return error_string(FileAccess.get_open_error())
	file.store_buffer(bytes)
	file.close()
	return ""


static func _shorten(sections: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for short_name: String in LegacySweImporter.SWE_SECTIONS:
		var long_name: String = LegacySweImporter.SWE_SECTIONS[short_name]
		var aliases: Dictionary = LegacySweImporter.SWE_KEYS.get(long_name, {})
		var rows: Array = []
		for entry: Variant in sections.get(long_name, []):
			if not entry is Dictionary:
				continue
			var shortened: Dictionary = {}
			for field: String in entry:
				var key: Variant = aliases.find_key(field)
				if key == null:
					key = LegacySweImporter.SWE_KEYS_COMMON.find_key(field)
				shortened[field if key == null else key] = entry[field]
			rows.append(shortened)
		out[short_name] = rows
	return {"S0": out, "SB1": {"AJUSTES": []}}
