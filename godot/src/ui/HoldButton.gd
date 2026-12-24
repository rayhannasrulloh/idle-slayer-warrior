class_name HoldButton
extends Button
## Button that repeats its action while held, faster the longer it is held.
## A short tap acts once. `on_action` runs once per step; `on_released` runs once
## at the end, for work that is too heavy per step (writing the save).

const HOLD_DELAY: float = 0.4
const FIRST_INTERVAL: float = 0.15
const MIN_INTERVAL: float = 0.035
const SPEED_UP: float = 0.9

var on_action: Callable
var on_released: Callable
var _held: bool = false
var _repeated: bool = false
var _wait: float = 0.0
var _interval: float = FIRST_INTERVAL


func _ready() -> void:
	set_process(false)
	button_down.connect(_on_down)
	pressed.connect(_on_pressed)


func _on_down() -> void:
	_held = true
	_repeated = false
	_wait = HOLD_DELAY
	_interval = FIRST_INTERVAL
	set_process(true)


## Sliding off the button ends the hold. Uses the event, because the global mouse
## position is the system cursor and may differ from the touch.
func _gui_input(event: InputEvent) -> void:
	if _held and event is InputEventMouse and not Rect2(Vector2.ZERO, size).has_point((event as InputEventMouse).position):
		_stop()


## Fires on release. After a hold the steps are already done.
func _on_pressed() -> void:
	if _repeated:
		return
	on_action.call()
	if on_released.is_valid():
		on_released.call()


func _process(delta: float) -> void:
	# The button disables itself while the next step is not affordable or waits
	# for the server, which clears its own pressed state. So follow the finger.
	if not _held or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or not is_visible_in_tree():
		_stop()
		return
	_wait -= delta
	if _wait > 0.0 or disabled:
		return
	_wait = _interval
	_interval = maxf(MIN_INTERVAL, _interval * SPEED_UP)
	_repeated = true
	on_action.call()


func _stop() -> void:
	if not _held:
		return
	_held = false
	set_process(false)
	if _repeated and on_released.is_valid():
		on_released.call()


func _notification(what: int) -> void:
	# The finger turned out to be scrolling the tab.
	if what == NOTIFICATION_SCROLL_BEGIN or what == NOTIFICATION_EXIT_TREE:
		_stop()
