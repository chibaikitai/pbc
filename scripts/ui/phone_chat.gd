class_name PhoneChat
extends RefCounted
## Rules of the Chat App (kept apart from its presentation in Smartphone): one conversation with
## the player's friend, whose messages arrive one at a time. No nodes, so unit tests can use it.
## The text lives in GameText (phone.chat.*).

## The friend's messages in the order they arrive.
const MESSAGE_KEYS: Array[String] = ["phone.chat.msg_1", "phone.chat.msg_2", "phone.chat.msg_3"]

## A message up to this long (characters) is read while the friend types the next one; a longer
## one gets READ_SECONDS_PER_CHAR more for each extra character before the friend starts typing.
const QUICK_READ_CHARS: int = 30
const READ_SECONDS_PER_CHAR: float = 0.05

## How many of MESSAGE_KEYS have arrived so far (0 = none yet).
var arrived_count: int = 0


## Delivers the next message. Returns false when all of them have already arrived.
func deliver_next() -> bool:
	if is_complete():
		return false
	arrived_count += 1
	return true


## Delivers every message that has not arrived yet.
func deliver_all() -> void:
	arrived_count = MESSAGE_KEYS.size()


func has_messages() -> bool:
	return arrived_count > 0


func is_complete() -> bool:
	return arrived_count >= MESSAGE_KEYS.size()


## The text keys of the messages that have arrived, oldest first.
func arrived_keys() -> Array[String]:
	return MESSAGE_KEYS.slice(0, arrived_count)


## Seconds of quiet before the friend starts typing the next message, so the player can read the
## newest one first: none before the first message or after a short one (msg 1 -> 2 keeps its
## pace), about 1.9 s after the long second message (#155).
func reading_time_before_next() -> float:
	if not has_messages() or is_complete():
		return 0.0
	var newest: String = GameText.get_text(MESSAGE_KEYS[arrived_count - 1])
	return maxf(0.0, float(newest.length() - QUICK_READ_CHARS) * READ_SECONDS_PER_CHAR)


## Back to an empty conversation (a new run).
func reset() -> void:
	arrived_count = 0
