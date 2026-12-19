class_name PhoneChat
extends RefCounted
## Rules of the Chat App (kept apart from its presentation in Smartphone): one conversation with
## the player's friend, whose messages arrive one at a time. No nodes, so unit tests can use it.
## The text lives in GameText (phone.chat.*).

## The friend's messages in the order they arrive.
const MESSAGE_KEYS: Array[String] = ["phone.chat.msg_1", "phone.chat.msg_2", "phone.chat.msg_3"]

## Seconds the friend "types" before a message arrives. The third one waits longer, so the
## player can read the second (the long warning) first.
const TYPING_TIME: float = 1.3
const LONG_TYPING_TIME: float = 5.0

## How many of MESSAGE_KEYS have arrived so far (0 = none yet).
var arrived_count: int = 0


## Delivers the next message. Returns false when all of them have already arrived.
func deliver_next() -> bool:
	if is_complete():
		return false
	arrived_count += 1
	return true


## How long the friend types before the next message arrives (0.0 when all have arrived).
func typing_time() -> float:
	if is_complete():
		return 0.0
	return LONG_TYPING_TIME if arrived_count == 2 else TYPING_TIME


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


## Back to an empty conversation (a new run).
func reset() -> void:
	arrived_count = 0
