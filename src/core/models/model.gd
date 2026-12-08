extends RefCounted
## Base class for plain data models.
##
## Every script variable that does not start with "_" is saved by to_dict()
## and restored by load_dict(). JSON turns every number into a float, so
## load_dict() converts values back to the type of the field's default value.


func to_dict() -> Dictionary:
	var out := {}
	for key in field_names():
		out[key] = _deep_copy(get(key))
	return out


func load_dict(data: Dictionary) -> void:
	for key in field_names():
		if data.has(key):
			set(key, _coerce(data[key], get(key)))


func field_names() -> Array:
	var names: Array = []
	for prop in get_property_list():
		var usage: int = prop["usage"]
		var prop_name: String = prop["name"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not prop_name.begins_with("_"):
			names.append(prop_name)
	return names


static func _coerce(value: Variant, current: Variant) -> Variant:
	match typeof(current):
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return float(value)
		TYPE_STRING:
			return str(value)
		TYPE_BOOL:
			return bool(value)
		TYPE_DICTIONARY:
			return _deep_copy(value) if value is Dictionary else {}
		TYPE_ARRAY:
			return _deep_copy(value) if value is Array else []
	return value


static func _deep_copy(value: Variant) -> Variant:
	if value is Dictionary or value is Array:
		return value.duplicate(true)
	return value
