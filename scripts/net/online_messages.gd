class_name OnlineMessages
extends RefCounted
## What the computers of an online match say to each other (OnlineSession over NetLink): arrays of
## plain data whose first entry is the kind.

## Another number means another version of the game.
const VERSION := 2
const SHAPES := {
	# From the host: a question that only the password answers; who a guest is, and the pass that
	# brings it back to its place; or why it does not come in.
	"hello": [TYPE_INT, TYPE_PACKED_BYTE_ARRAY],
	"welcome": [TYPE_INT, TYPE_PACKED_BYTE_ARRAY],
	"no": [TYPE_STRING],
	# The lobby (LobbyRoom); what is going to be played.
	"places": [TYPE_ARRAY],
	"plan": [TYPE_DICTIONARY],
	# Number of the match, everything a table needs, seats and bots, entries of the course before it.
	"match": [TYPE_INT, TYPE_DICTIONARY, TYPE_DICTIONARY, TYPE_ARRAY, TYPE_INT],
	# Number of the match, place in the course, who, the decision, mark of the referee after it.
	"course": [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_DICTIONARY, TYPE_STRING],
	# Number of the match, seats and bots from now on, and why.
	"seats": [TYPE_INT, TYPE_DICTIONARY, TYPE_ARRAY, TYPE_STRING],
	"over": [TYPE_INT],
	# From a guest: version, content, name, proof and pass; the hero it looks at or takes; a
	# decision; "my table went wrong".
	"join": [TYPE_INT, TYPE_STRING, TYPE_STRING, TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_BYTE_ARRAY],
	"pick": [TYPE_STRING, TYPE_BOOL],
	"move": [TYPE_INT, TYPE_DICTIONARY],
	"again": [TYPE_INT],
	# From both, all the time: still there.
	"here": [],
}


## Whether it is one of these, with entries of the right types.
static func fits(message: Array) -> bool:
	var shape: Variant = SHAPES.get(message[0])
	return shape != null and message.size() == shape.size() + 1 \
		and range(shape.size()).all(func(i: int) -> bool: return typeof(message[i + 1]) == shape[i])


## The same on two computers whose heroes, villains and locations are the same.
static func content_mark() -> String:
	var sum := HashingContext.new()
	sum.start(HashingContext.HASH_MD5)
	for path: String in ["chaos.json", "scenario.json"] + _data_files("heroes") + _data_files("villains") + _data_files("locations"):
		# Git may give the lines of a text another ending on Windows.
		sum.update((path + FileAccess.get_file_as_string("res://data/" + path).replace("\r", "")).to_utf8_buffer())
	return sum.finish().hex_encode()


static func _data_files(folder: String) -> Array:
	var files := Array(DirAccess.get_files_at("res://data/" + folder)).filter(func(file: String) -> bool: return file.ends_with(".json"))
	files.sort()
	return files.map(func(file: String) -> String: return folder + "/" + file)
