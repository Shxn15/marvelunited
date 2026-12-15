extends VillainBehaviour
## Bullseye: K.O. markers count towards the defeat (data: ko_limit); no BAM! follows.


func on_knock_out(_g: GameController, _hero: HeroState) -> bool:
	return true
