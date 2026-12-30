extends Area2D

@onready var roomManager = get_node("/root/RoomManager")
# Called when the node enters the scene tree for the first time.
func _ready():
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta):
	pass


func _on_body_entered(body):
	if body is Player and not roomManager.level_finished:
		body.block()
		body.snap_to(position)
		roomManager.finish_level()
