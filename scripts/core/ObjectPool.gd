class_name ObjectPool
extends RefCounted

var pool: Array[Node] = []
var scene: PackedScene
var parent_node: Node

func _init(p_scene: PackedScene, p_parent: Node, initial_capacity: int = 50) -> void:
	scene = p_scene
	parent_node = p_parent
	for i in range(initial_capacity):
		var inst = scene.instantiate()
		inst.visible = false
		inst.set_process(false)
		parent_node.add_child(inst)
		pool.append(inst)

func acquire() -> Node:
	if pool.is_empty():
		var inst = scene.instantiate()
		parent_node.add_child(inst)
		return inst
	var inst = pool.pop_back()
	inst.visible = true
	inst.set_process(true)
	return inst

func release(inst: Node) -> void:
	inst.visible = false
	inst.set_process(false)
	pool.append(inst)
