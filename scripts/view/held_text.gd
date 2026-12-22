class_name HeldText
extends RefCounted
## The text of a BAM! that stays readable while the game goes on: following steps show
## theirs below it. It gives way to the first new text after its reading time, so nothing
## moves under the eyes of somebody who is still reading.

var title := ""
var text := ""
var _left := 0.0


func keep(p_title: String, p_text: String, seconds: float) -> void:
	title = p_title
	text = p_text
	_left = seconds


func drop() -> void:
	text = ""
	_left = 0.0


func advance(delta: float) -> void:
	_left = maxf(0.0, _left - delta)


## True while another text has to go below this one instead of replacing it.
func stands(other: String) -> bool:
	return _left > 0.0 and not text.is_empty() and other != text
