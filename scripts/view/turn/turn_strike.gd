extends RefCounted
## The blow with which a turn banner arrives: darkness, one flash, portrait and name are
## hammered on and everything rattles like loose sheet metal. The painted flames keep their
## own look and size. Counted in the exposures of turn_impulse.gd (60 per second);
## strengths: design/studio.tres, "Zugbanner".

static var studio_profile := preload("res://design/studio.tres")
const HIT := 5
const ROLE := 10
## From here on everything lies still until the banner leaves.
const REST := 28
## Exposure -> size of what is hammered on: from close to the eye down to its place,
## a little too deep and back.
const FACE := {3: 1.7, 4: 1.34, 5: 1.12, 6: 1.08, 7: 0.94, 8: 1.04, 9: 0.99}
const TITLE := {5: 1.3, 6: 1.14, 7: 0.95, 8: 1.03}
const CAPTION := {10: 1.25, 11: 1.1, 12: 0.96}
## The same blow in the common beat (turn_impulse.gd, `shown`): one clear pose after the other.
const FACE_BEATS := {3: 1.7, 4: 1.34, 5: 1.12, 9: 0.95, 13: 1.02}
const TITLE_BEATS := {5: 1.16, 9: 0.96, 13: 1.02}
const CAPTION_BEATS := {9: 1.18, 13: 0.96}
## Afterwards portrait and lettering keep the beat with the flames: a hand-drawn line that is
## redrawn. x, y in pixels, z as in rattle().
const REDRAWN := [Vector3(0, 0, 0), Vector3(1.3, -0.9, 1.0), Vector3(-1.1, 0.7, -0.8)]
## The night before the blow, and the flash behind the banner in it.
const NIGHT := {1: 0.42, 2: 0.60, 3: 0.68, 4: 0.72}
const FLASH := {5: 0.92, 6: 0.42, 7: 0.14}
const DIM := 0.29
const NIGHT_COLOR := Color(0.008, 0.017, 0.055)


## Colour behind the banner at this exposure; `leaving` runs from 0 to 1 on the way out.
static func backdrop(at: int, hostile: bool, leaving: float) -> Color:
	var flash: float = FLASH.get(at, 0.0) * studio_profile.banner_blitz
	var night: float = 0.0 if at <= 0 else NIGHT.get(at, DIM)
	if flash <= 0.0:
		return Color(NIGHT_COLOR, night * (1.0 - leaving))
	return Color(Color("#ffe3c4") if hostile else Color("#dcfaff"), minf(flash, 1.0))


## How much larger than at rest something is, with the strength from the studio profile.
static func swell(sizes: Dictionary, at: int) -> float:
	return lerpf(1.0, sizes.get(at, 1.0), studio_profile.banner_ausschlag)


static func redrawn(at: int, phase: int) -> Vector3:
	if at < REST or at >= 61:
		return Vector3.ZERO
	return REDRAWN[posmod(floori((at - HIT) / 4.0) + phase, REDRAWN.size())] * studio_profile.banner_takt


## Where a loose part is thrown at this exposure: x, y in pixels, z as a share of the turn.
## Every part gets its own `phase`, so that they knock against each other.
static func rattle(at: int, phase: float) -> Vector3:
	if at < HIT or at >= REST:
		return Vector3.ZERO
	var swing := 13.0 * exp(-(at - HIT) / 4.6)
	if at > ROLE:
		swing += 8.0 * exp(-(at - ROLE) / 4.0)
	swing *= studio_profile.banner_scheppern * studio_profile.wackeln_staerke
	return Vector3(0.7 * cos(at * 2.55 + phase), sin(at * 2.9 + phase * 1.7), cos(at * 2.2 + phase * 2.3)) * swing
