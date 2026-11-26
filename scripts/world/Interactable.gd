class_name Interactable
extends Area3D

signal interacted(player: Node)
signal held_tick(player: Node, delta: float)

@export var prompt_text: String = "Interact"
@export var interaction_id: String = ""
@export var is_hold_action: bool = false
@export var enabled: bool = true

var custom_prompt_callable: Callable = Callable()


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	monitorable = true


func get_prompt(player: Node) -> String:
	if not enabled:
		return ""
	if custom_prompt_callable.is_valid():
		return str(custom_prompt_callable.call(player))
	return prompt_text


func trigger(player: Node) -> void:
	if not enabled:
		return
	interacted.emit(player)


func tick_hold(player: Node, delta: float) -> void:
	if not enabled:
		return
	held_tick.emit(player, delta)
