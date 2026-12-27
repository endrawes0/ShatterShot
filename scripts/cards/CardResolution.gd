extends RefCounted
class_name CardResolution

# A rejected play has an error and makes no changes. Scene effects run only
# after the deck transaction, since breaking the last brick resets the piles.
var card_id: String = ""
var error: String = ""
var message: String = ""
var destroy_count: int = 0
var widen_turns: int = 0
var haste_turns: int = 0
var parry: bool = false
var riposte: bool = false

func reject(reason: String) -> CardResolution:
	error = reason
	return self
