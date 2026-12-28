extends RefCounted
## Whose phone plays which hero. A single phone plays all of them. With more, everybody plays the
## heroes he has chosen, and those nobody has chosen are played by the bot. For a phone that has
## gone another one plays until it is back.

const Phones := preload("res://scripts/tv/phones.gd")
## Nobody: the bot plays this hero.
const BOT := 0
## The mouse and the keys at the PC, while the only phone leads the villain.
const PC := -1
## Nobody has said yet who leads the villain.
const OPEN := -1

var _phones: Phones
## Selection: hero -> number of the phone that chose him.
var chosen := {}
## Match: index of the hero -> number of a phone, or BOT.
var at := {}
## Super Villain: number of the phone that leads him, 0 for the PC, OPEN.
var villain := OPEN
## Whether a player leads the villain in this match at all.
var led := false
## More than one phone was there when the seats were given out.
var shared := false


func _init(phones: Phones) -> void:
	_phones = phones


## Everybody sits down for this match. `bots`: whether the bot can play at all here. Returns the
## heroes nobody plays.
func give_out(game: GameController, bots: bool) -> Array:
	at.clear()
	var numbers := _phones.with_us().map(func(p: Phones.Phone) -> int: return p.number)
	led = game.super_villain != null
	if led and not numbers.is_empty():
		if villain == OPEN or (villain > 0 and villain not in numbers):
			villain = numbers.back()
		# Whoever leads him plays no hero; with a single phone the heroes stay at the PC.
		numbers.erase(villain)
		if numbers.is_empty():
			shared = false
			for index: int in game.heroes.size():
				at[index] = PC
			return []
	shared = numbers.size() > 1
	# Online, some are played at other screens.
	var here := range(game.heroes.size()).filter(func(i: int) -> bool: return not game.away_heroes.has(i))
	var without := numbers.duplicate()
	for index: int in here:
		var number := int(chosen.get(game.heroes[index].id, -1)) if shared else -1
		if number in numbers or (number == BOT and bots):
			at[index] = number
			without.erase(number)
	# Whoever has none gets the next that is free (a match that goes on after a restart).
	for index: int in here:
		if not at.has(index):
			at[index] = without.pop_front() if not without.is_empty() \
				else numbers[index % numbers.size()] if not numbers.is_empty() and (not shared or not bots) else BOT if shared else 1
	return left_over()


## The heroes for the bot, only with several phones: the only one plays everybody.
func left_over() -> Array:
	return at.keys().filter(func(index: int) -> bool: return at[index] == BOT) if shared else []


## Somebody takes a hero for himself, out of the hands of the bot or of another phone.
func take(phone: Phones.Phone, index: int) -> void:
	at[index] = phone.number
	shared = shared or _phones.with_us().filter(func(p: Phones.Phone) -> bool: return not (led and p.number == villain)).size() > 1


## The phone that plays this hero now; null if it is up to the bot, or without any phone.
func player_of(index: int) -> Phones.Phone:
	var number := int(at.get(index, BOT))
	if number == PC:
		return null
	var phone := _phones.of_number(number)
	if phone != null and phone.with_us():
		return phone
	return _stand_in() if number != BOT or not shared else null


## The first phone that is here, better not that of the villain.
func _stand_in() -> Phones.Phone:
	for other in _phones.here():
		if not (led and other.number == villain):
			return other
	return _phones.leader()


## The phone that leads the villain; null if he sits at the PC.
func villain_player() -> Phones.Phone:
	if not led or villain <= 0:
		return null
	var phone := _phones.of_number(villain)
	return phone if phone != null and phone.with_us() else _phones.leader()


func villain_name() -> String:
	var phone := villain_player()
	return "HANDY %d" % phone.number if phone != null else ""


## Somebody wants to lead the villain himself, or gives him back to the PC.
func lead(number: int) -> void:
	villain = number


## Whether all heroes are played with the mouse at the PC.
func only_villain() -> bool:
	return led and not at.is_empty() and at.values().all(func(number: int) -> bool: return number == PC)


func plays(phone: Phones.Phone, index: int) -> bool:
	return player_of(index) == phone


## His own heroes, also while somebody else plays for him or for them.
func of_phone(phone: Phones.Phone) -> Array:
	var own := at.keys().filter(func(index: int) -> bool: return player_of(index) == phone)
	own.sort()
	return own


## A stand-in: the phone it belongs to is away.
func stands_in(phone: Phones.Phone, index: int) -> bool:
	return player_of(index) == phone and int(at.get(index, phone.number)) not in [phone.number, BOT]


## How the TV and the others call who plays this hero: "" for the bot.
func name_of(index: int) -> String:
	if int(at.get(index, BOT)) == PC:
		return "AM PC"
	var phone := player_of(index)
	return "HANDY %d" % phone.number if phone != null else ""
