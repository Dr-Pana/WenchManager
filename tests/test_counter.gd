extends SceneTree
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func fixture(amount: int = 90) -> Simulation:
	var sim := Simulation.new()
	sim.counter_service_enabled = true
	sim.start_new_night(12)
	var table: Dictionary = sim._make_table(1, "Table 1", "laborer", 3)
	table["active_wench"] = "Brakka"
	table["is_unserved"] = false
	sim.tables.append(table)
	sim.stock["cheap_ale"] = amount
	sim._begin_table_processing()
	return sim

func settle(sim: Simulation) -> Dictionary:
	var o := sim.pending_order.duplicate(true)
	var quantity := mini(o["quantity"], sim.stock[o["stock_key"]])
	var due: int = o.tender - quantity * o.unit_price
	var coins := []
	for value in [5,2,1]:
		for i in mini(sim.till[value] + o.payment[value], int(due/value)):
			coins.append(value)
			due -= value
	return sim.submit_counter_order(o.id, {o.product: quantity}, coins, due != 0)

func check_fit(ui, stage: String) -> void:
	for frame in 4: await process_frame
	var body: Control = ui.scroll.get_child(0)
	print(stage, " body ", body.size, " available ", ui.scroll.size)
	check(body.size.y <= ui.scroll.size.y, stage + " needs no page scrolling")

func run() -> void:
	var sim := fixture()
	check(sim.phase == Simulation.Phase.AWAITING_ORDER and sim.hour_in_progress, "Order pauses the active hour")
	check(sim.stock["cheap_ale"] == 90 and sim.gold == 0, "Presenting order spends nothing")
	var o := sim.pending_order.duplicate(true)
	var sample: Dictionary = sim.tables[0].duplicate()
	sample.liquor_preference = "cheap wine"
	for n in 8:
		sim.hour = n
		var offer := sim._make_counter_order(sample)
		check(offer.tender in [9,10] and offer.tender == offer.payment[1]+2*offer.payment[2]+5*offer.payment[5], "A nine-unit bill never receives fifteen")
	sim.hour = 0
	var opening := sim.till.duplicate()
	sim.till[1] = 0
	check(sim.can_make_change(), "Two still possible without ones")
	sim.till[2] = 0
	check(not sim.can_make_change(), "Fives alone cannot make two")
	sim.till[2] = 12
	check(not sim.submit_counter_order(o.id, {"cheap ale":3}, [1,1]).accepted and sim.till[1]==0, "Exact value cannot spend missing coins")
	sim.till = opening.duplicate()
	var snapshot := sim.stock.duplicate()
	check(not sim.submit_counter_order(o["id"], {"mead": 3}, [2])["accepted"], "Wrong items rejected")
	check(not sim.submit_counter_order(o["id"], {"cheap ale": -3}, [2])["accepted"], "Negative quantities rejected")
	check(not sim.submit_counter_order(o["id"], {"cheap ale": 3.0}, [2])["accepted"], "Noninteger quantities rejected")
	var short := fixture()
	var extra := fixture()
	short.submit_counter_order(o.id, {"cheap ale":3}, [])
	extra.submit_counter_order(o.id, {"cheap ale":3}, [2,1])
	check(short.gold == 5 and short.receipts[0].change == 0, "Short change retained")
	check(extra.gold == 2 and extra.receipts[0].change == 3, "Patrons pocket excess")
	check(short.tables[0].rowdiness > extra.tables[0].rowdiness and short.tables[0].satisfaction < extra.tables[0].satisfaction, "Short change angers patrons")
	var merchant := fixture()
	merchant.tables[0].archetype = "merchant"
	merchant.submit_counter_order(merchant.pending_order.id, {"cheap ale":3}, [])
	check(merchant.tables[0].satisfaction == short.tables[0].satisfaction - 1, "Merchants notice short change")
	var guests := fixture()
	var officer: Dictionary = guests._make_table(2,"Table 2","occupation officer",1)
	officer.active_wench = "Brakka"
	check(guests.calm_percent(officer) == 25, "Officers resist persuasion")
	var noble: Dictionary = guests._make_table(3,"Table 3","noble",1)
	guests._update_table_rowdiness_for_table(noble,1)
	check(noble.satisfaction == GameConfig.OUT_OF_STOCK_SATISFACTION_PENALTY - 1, "Nobles dislike partial orders")
	var veteran: Dictionary = guests._make_table(4,"Table 4","veteran",1)
	var worker: Dictionary = guests._make_table(5,"Table 5","laborer",1)
	for party in [veteran, worker]: guests._update_table_rowdiness_for_table(party,0)
	check(is_equal_approx(veteran.rowdiness - worker.rowdiness,0.5), "Veterans grow louder")
	var stuck := fixture()
	officer.active_wench = stuck.pending_order.server
	noble.active_wench = "Mimi"
	noble.rowdiness = 0.0
	stuck.tables.append_array([officer,noble])
	var runner: Dictionary = stuck._wench_for_table(stuck.tables[0])
	var starting: int = runner.stamina
	stuck.till = {1:0,2:0,5:1}
	check(stuck.exchange_next_door(o.id) and stuck.can_make_change() and stuck.till[1]==5, "Neighbor breaks a five")
	check(not stuck.exchange_next_door(o.id), "Exchange cannot repeat")
	check(officer.rowdiness == 1 and officer.event_chance > 0 and noble.rowdiness == 0 and stuck.tables[0].rowdiness == 0, "Only the runner's other tables wait")
	check(runner.stamina == starting, "Errand does not interrupt service")
	stuck._update_staff_after_hour()
	check(runner.stamina == starting - 2, "One table plus one errand charged once")
	var exact := fixture()
	for n in 20:
		exact.hour = n
		exact.pending_order = exact._make_counter_order(exact.tables[0])
		if exact.pending_order.tender == 3: break
	check(exact.pending_order.tender == 3 and exact.submit_counter_order(exact.pending_order.id, {"cheap ale":3}, []).accepted and exact.gold==3, "Exact payment needs no change")
	check(sim.stock == snapshot and sim.gold == 0 and sim.receipts.is_empty(), "Invalid attempts have no economic effect")
	sim.advance_hour()
	sim.process_next_table()
	check(sim.pending_order == o and sim.hour == 0, "Hour and next-table inputs cannot bypass pending order")
	check(settle(sim)["accepted"], "Correct tray and change accepted")
	check(sim.till == {1:16,2:11,5:7}, "One five received; two returned")
	check(sim.gold == 3 and sim.stock["cheap_ale"] == 87 and sim.receipts.size() == 1, "Single settlement deducts stock and books net payment once")
	check(not sim.submit_counter_order(o["id"], {"cheap ale": 3}, [2])["accepted"] and sim.gold == 3, "Duplicate settlement rejected")
	sim.start_new_night(12)
	check(sim.pending_order.is_empty() and sim.receipts.is_empty(), "Restart clears order and receipts")
	check(not sim.submit_counter_order(o["id"], {"cheap ale": 3}, [2])["accepted"], "Prior-night order rejected")
	for amount in [0, 2, 3]:
		sim = fixture(amount)
		settle(sim)
		check(sim.gold == amount and sim.stock["cheap_ale"] == 0, "Short or exact stock settles only delivered items")
		var receipt: Dictionary = sim.receipts[0]
		check(receipt["tender"] - receipt["change"] == receipt["sale"], "Payment is conserved")
	sim = fixture()
	sim.submit_counter_order(sim.pending_order["id"], {}, [], true)
	check(sim.gold == 0 and sim.stock["cheap_ale"] == 90 and sim.receipts[0]["skipped"], "Decline refunds all payment and spends no stock")
	for amount in [0, 2, 3]:
		sim = fixture(amount)
		sim.pending_order.clear()
		sim.phase = Simulation.Phase.AWAITING_CHOICE
		var table: Dictionary = sim.tables[0]
		table["rowdiness"] = 11.0
		sim.pending_choices = [sim._choice("free_round", "Free round", table)]
		var result := sim.apply_choice(sim.pending_choices[0]["id"])
		check(table.rowdiness == (7.0 if amount == 3 else 9.0 if amount == 2 else 10.0), "Laborers reward only a full free round")
		var expected: int = {0: -1, 2: 0, 3: 2}[amount]
		check(table["satisfaction"] == expected and str(result["log_lines"].back()).contains("Delivered"), "Free round reports actual effects including exact-stock fulfillment")
	# Ten full nights exercise arrival, assignment, orders, decisions, departures, recovery and closing.
	for seed_value in range(10):
		sim = Simulation.new()
		sim.counter_service_enabled = true
		sim.start_new_night(seed_value)
		var budget := 1000
		while sim.phase != Simulation.Phase.CLOSED and budget > 0:
			budget -= 1
			match sim.phase:
				Simulation.Phase.BETWEEN_HOURS: sim.advance_hour()
				Simulation.Phase.ADMITTING: sim.process_next_client_entry()
				Simulation.Phase.AWAITING_ASSIGNMENT:
					for w in sim.wenches:
						if w["current_state"] == "serving":
							sim.assign_wench_to_pending_table(w["name"], sim.pending_table_assignments[0]["visit_id"], sim.night_serial)
							break
				Simulation.Phase.AWAITING_ORDER: settle(sim)
				Simulation.Phase.PROCESSING: sim.process_next_table()
				Simulation.Phase.AWAITING_CHOICE: sim.apply_choice(sim.pending_choices.back()["id"])
		var sales := 0
		for receipt in sim.receipts: sales += receipt["sale"]
		check(budget > 0 and sim.hour == 8 and sim.tables.is_empty(), "Counter night reaches closing")
		check(sim.till[1]+2*sim.till[2]+5*sim.till[5] == 70+sales, "Till conserved at closing")
		check(sim.gold == sales, "Night sales match counter receipt ledger")
	# Exercise real scene controls and layout, not just simulation calls.
	var ui = load("res://CounterMain.tscn").instantiate()
	ui.settings.path = "user://test-counter-settings.cfg"
	root.add_child(ui)
	await process_frame
	ui.timer.stop()
	check(ui.sim.counter_service_enabled and not ui.next_button.disabled, "Default scene enables counter service")
	ui.sim = fixture()
	ui._apply({})
	check(ui.floor_view.trip == "collect" and ui.timer.is_stopped(), "Server collects the ticket before counter input")
	ui._serve()
	check(ui.sim.receipts.is_empty(), "No early settlement during collection")
	ui.floor_view._process(.75)
	check(ui.floor_view.actors.Brakka.moving, "Courier moves toward the bar")
	ui.floor_view._process(2)
	check(ui.floor_view.waiting == "Brakka", "Server waits at counter")
	ui.timer.stop()
	await process_frame
	await check_fit(ui, "Payment")
	var old_order: String = ui.sim.pending_order.id
	ui._show_guide()
	await process_frame
	check(ui.guide.visible and ui.timer.paused and not ui.floor_view.is_processing(), "Guide pauses play")
	check(ui.guide.size.y < root.get_visible_rect().size.y, "Guide fits the viewport")
	ui.guide.hide()
	check(not ui.timer.paused and ui.floor_view.is_processing() and ui.sim.pending_order.id == old_order, "Resume the same order")
	check(ui.incoming.visible and ui.serve_button.disabled, "Payment mat opens before service")
	ui._add_product("cheap ale")
	ui._add_coin(2)
	check(ui.tray.is_empty() and ui.change_coins.is_empty(), "Shortcuts respect pickup")
	ui.payment_row.get_child(0).pressed.emit()
	check(ui.uncollected.is_empty() and ui.sim.gold == 0, "Pickup stages payment only")
	await check_fit(ui, "Service")
	check(ui.serve_button.get_global_rect().end.y <= root.get_visible_rect().size.y, "Serve action stays in fixed footer")
	check(not ui.serve_button.disabled and ui.host_portrait.texture != null, "Pending order exposes server portrait and controls")
	ui.shelf_buttons[0].pressed.emit()
	ui.tray_art.item_removed.emit("cheap ale")
	check(ui.tray.get("cheap ale", 0) == 0 and ui.sim.stock["cheap_ale"] == 90, "Removing staged mug returns it without spending inventory")
	ui.shelf_buttons[0].pressed.emit()
	ui.shelf_buttons[0].pressed.emit()
	ui.shelf_buttons[0].pressed.emit()
	var before_cash: Dictionary = ui.sim.till.duplicate()
	ui._add_coin(1)
	ui._undo_coin()
	ui._add_coin(2)
	ui._add_coin(1)
	ui._clear_tray()
	check(ui.effects.flights.size() >= 6 and ui.change_coins.is_empty() and ui.sim.till == before_cash, "Rapid change and undo are visual until settlement")
	ui.effects._process(.21)
	check(ui.effects.flights[0].landed and ui.effects.clips[1].data != ui.effects.clips[2].data and ui.effects.clips[2].data != ui.effects.clips[5].data, "Coin impacts fire independently of settlement")
	ui.effects._process(.6)
	check(ui.effects.flights.is_empty() and ui.sim.receipts.is_empty(), "Effects finish without charging")
	for i in 3: ui._add_product("cheap ale")
	ui.coin_buttons[1].pressed.emit()
	ui.serve_button.pressed.emit()
	ui.timer.stop()
	check(ui.sim.gold == 3 and ui.sim.receipts.size() == 1, "Shelf, coin and serve signals settle a real transaction")
	check(ui.floor_view.trip == "deliver" and ui.timer.is_stopped(), "Delivery precedes next table")
	ui._start_night()
	check(ui.floor_view.trip == "" and ui.floor_view.visitors.is_empty(), "Restart cancels journeys")
	check(ui.tray.is_empty() and ui.change_coins.is_empty() and ui.order_id.is_empty(), "Scene restart clears staged tray and payment")
	await process_frame
	check(ui.next_button.get_global_rect().end.y <= root.get_visible_rect().size.y, "Primary footer stays on screen")
	ui.sim = fixture()
	ui._apply({})
	ui.timer.stop()
	ui.floor_view._process(2)
	check(not ui.ticket.text.contains("Return 7"), "Ticket conceals answer")
	ui._start_night()
	var t: Dictionary = ui.sim._make_table(2, "Table 2", "laborer", 2)
	ui.sim.tables.append(t)
	ui._refresh()
	ui.sim.tables.clear()
	ui._refresh()
	check(ui.floor_view.departures_pending(), "Door waits for outgoing guests")
	ui.floor_view._process(2)
	check(not ui.floor_view.departures_pending(), "Admissions resume after exit")
	var incoming: Dictionary = ui.sim._make_table(2, "Table 2", "occupation officer", 3)
	ui.sim.tables.append(incoming)
	ui.sim.pending_table_assignments = [incoming]
	ui.sim.phase = Simulation.Phase.AWAITING_ASSIGNMENT
	ui._apply({})
	ui._select_table(4)
	await check_fit(ui, "Assignment")
	check(ui.staff_cards.Lysa.detail.text.contains("65%") and ui.staff_cards.Brakka.detail.text.contains("25%"), "Officer assignment shows contextual odds")
	check(ui.floor_view.visitors[incoming.visit_id].mood_at < 0, "Replacement group starts with no old reaction")
	incoming.satisfaction = 3
	incoming.rowdiness = 13.5
	ui._refresh()
	var party: Dictionary = ui.floor_view.visitors[incoming.visit_id]
	check(party.happier and party.louder and party.mood == 3 and party.noise == 13.5, "Joy and danger can rise together")
	var hover: String = ui.floor_view._get_tooltip(ui.floor_view.center_for(2))
	check(hover.contains("+3") and hover.contains("13.5") and hover.contains("15 percentage"), "Hover shows both values and officer modifier")
	await process_frame
	incoming.rowdiness = 9.5
	ui._refresh()
	check(not party.louder and party.mood == 3, "Calming does not reduce happiness")
	check(ui.selected_slot == 2 and ui.floor_view.assign_slot == 2, "Reused table stays locked to incoming group")
	ui._start_night()
	ui.sim = fixture()
	ui.sim.till = {1:0,2:0,5:1}
	ui._apply({})
	ui.floor_view.finish_walk()
	ui._take_all()
	check(ui.neighbor.visible, "Impossible drawer opens event")
	ui.neighbor.hide()
	ui.neighbor.confirmed.emit()
	check(ui.floor_view.trip == "neighbor", "Assigned server goes for change")
	ui.floor_view.finish_walk()
	check(ui.sim.can_make_change() and ui.sim.receipts.is_empty() and not ui.serve_button.disabled, "Same ticket resumes after exchange")
	ui._start_night()
	ui.sim = fixture()
	ui.sim.pending_order.payment = {1:1,2:2,5:0}
	ui._apply({})
	ui.floor_view.finish_walk()
	var piece = ui.payment_row.get_child(0)
	piece.pressed.emit()
	piece.pressed.emit()
	check(ui.uncollected.size()==2 and ui._remaining(2)==13, "Same coin cannot be taken twice")
	ui._take_all()
	check(ui.effects.flights.size()==3 and ui.effects.flights.back().soft, "Collect all skips previously collected coins and softens the batch")
	check(ui._remaining(2)==14 and ui._remaining(1)==17 and ui.order_controls.visible, "Collect all stages only remaining coins")
	ui._start_night()
	var w: Dictionary = ui.sim.wenches[0]
	check(ui.effects.flights.is_empty(), "Restart cancels coin effects")
	ui.settings.popup_centered()
	ui.settings.sounds.value = 0
	ui.settings.pace.select(2)
	ui.settings.pace.item_selected.emit(2)
	ui.settings.filtering.button_pressed = true
	check(ui.timer.paused and ui.effects.volume == 0 and ui.floor_view.animation_rate == 1.5, "Settings pause service and apply speed and mute")
	ui.settings.hide()
	var saved := ConfigFile.new()
	check(saved.load(ui.settings.path) == OK and saved.get_value("audio","effects")==0 and saved.get_value("play","pace")==2 and saved.get_value("display","sharp"), "Preferences persist")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ui.settings.path))
	var drinks: int = ui.sim.stock.cheap_ale
	var ale: Button = ui.staff_cards.Lysa.drink
	ui.sim.give_house_drink("Lysa", ui.sim.night_serial)
	check(ale.disabled and ui.sim.stock.cheap_ale == drinks, "No stock wasted at full stamina")
	w.stamina = 1
	w.assigned_tables = [1]
	ui._refresh()
	await check_fit(ui, "Exhaustion warning")
	check(ui.staff_cards.Lysa.detail.text.contains("Exhaustion risk"), "Warn on last stamina point")
	ale.pressed.emit()
	check(w.stamina == 3 and w.assigned_tables == [1] and ui.sim.stock.cheap_ale == drinks-1, "Drink restores stamina without losing assignment")
	check(ale.disabled and ui.sim.gold == 0 and ui.sim.receipts.is_empty() and ui.sim.hour == 0, "House ale is not a sale or turn")
	w.stamina = 1
	ui.sim.give_house_drink("Lysa", ui.sim.night_serial)
	check(w.stamina == 1 and ui.sim.stock.cheap_ale == drinks-1, "One drink per server")
	ui._start_night()
	w = ui.sim.wenches[0]
	w.stamina = 4
	ui.sim.stock.cheap_ale = 0
	check(ui.sim.house_drink_gain(w)==0, "Empty stock blocks drinks")
	ui.sim.stock.cheap_ale = drinks
	w.current_state = "exhausted"
	check(ui.sim.house_drink_gain(w)==0, "Rest cannot be skipped")
	w.current_state = "serving"
	ui.sim.phase = Simulation.Phase.AWAITING_ORDER
	check(ui.sim.house_drink_gain(w)==0, "Cannot consume stock during settlement")
	ui.sim.phase = Simulation.Phase.AWAITING_ASSIGNMENT
	ui.sim.give_house_drink("Lysa",ui.sim.night_serial)
	check(w.stamina==5 and ui.sim.phase==Simulation.Phase.AWAITING_ASSIGNMENT, "New night resets allowance and caps gain during assignment")
	ui._start_night()
	check(ui.staff_cards.Lysa.button.tooltip_text.contains("Charm 7") and ui.staff_cards.Mimi.button.tooltip_text.contains("Service 8"), "Staff tooltips expose their specialties")
	var wins := 0
	for n in 30:
		var trial := fixture()
		var group: Dictionary = trial.tables[0]
		group.rowdiness = 10.0
		group.satisfaction = 0
		check(trial.calm_percent(group)==40,"Brakka neutral chance")
		group.active_wench = "Lysa"
		group.satisfaction = 2
		check(trial.calm_percent(group)==90,"Charm and mood affect odds")
		group.active_wench = "Brakka"
		group.satisfaction = 0
		trial.rng.seed = n
		settle(trial)
		if trial.pending_choices.is_empty() or trial.pending_choices[0].action != "calm": continue
		var before: float = group.rowdiness
		var mood: int = group.satisfaction
		var key: String = trial.pending_choices[0].id
		trial.apply_choice(key)
		trial.apply_choice(key)
		if group.rowdiness < before: wins += 1
		check((group.rowdiness == before-4 and group.satisfaction == mood) or (group.rowdiness == before and group.satisfaction == mood-1), "Talk resolves only once")
	check(wins>0 and wins<30, "Both outcomes exercised")
	ui.queue_free()
	await process_frame
	print("Counter: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
