class_name HudPart
extends Node
## Base for one piece of the HUD (a tab, popup or banner). GameHUD creates the
## parts, calls setup() and then build(); parts reach each other through `hud`.

var hud: GameHUD
var _state: GameState
var _combat: CombatLoop
var _kit: UiKit


func setup(owner_hud: GameHUD) -> void:
	hud = owner_hud
	_state = owner_hud._state
	_combat = owner_hud._combat
	_kit = owner_hud._kit
