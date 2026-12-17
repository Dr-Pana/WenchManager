extends SceneTree
## Run with a graphics display to capture the real Godot viewport.
func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var ui = load("res://CounterMain.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	ui.sim.start_new_night(12)
	var parties := ["laborer", "merchant", "noble", "veteran", "occupation officer", "laborer"]
	for slot in range(1, 7):
		var table: Dictionary = ui.sim._make_table(slot, "Table %d" % slot, parties[slot-1], mini(slot+1,6))
		table["active_wench"] = ["Lysa", "Brakka", "Mimi"][(slot - 1) % 3]
		table["is_unserved"] = false
		table["satisfaction"] = [-2,-1,0,3,1,2][slot-1]
		table["rowdiness"] = [2.0,6.0,0.0,13.5,10.0,4.0][slot-1]
		ui.sim.tables.append(table)
	ui.sim._sync_assignments()
	ui._apply(ui.sim._begin_table_processing())
	ui.timer.stop()
	ui.floor_view._process(2.0)
	ui._take_all()
	var order: Dictionary = ui.sim.pending_order
	for i in mini(3, order["quantity"]): ui._add_product(order["product"])
	ui._add_coin(5)
	ui._add_coin(2)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var target := ProjectSettings.globalize_path("user://counter.png")
	root.get_texture().get_image().save_png(target)
	print("Captured: ", target)
	quit()
