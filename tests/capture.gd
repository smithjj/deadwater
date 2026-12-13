extends SceneTree

# Run with a display and --script tests/capture.gd. No progress is written.
var game
func _initialize():
	call_deferred("capture")

func snap(key: String):
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("res://build/"+key+".png")
	print("Captured ",key," ",image.get_size())

func capture():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build"))
	FileAccess.open("res://build/.gdignore",FileAccess.WRITE).close()
	seed(145)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.autosave = false
	game.action("intel")
	await snap("intel")
	game.action("back")
	game.armory.primary = 0
	await snap("menu")
	game.action("guide")
	await snap("guide")
	game.action("armory")
	await snap("armory")
	game.action("tab/1")
	await snap("gear")
	game.action("tab/2")
	await snap("modules")
	game.action("tab/0")
	game.action("select/5")
	game.action("try")
	await snap("preview")
	game.leave_raid()
	game.action("settings")
	await snap("settings")
	game.action("range")
	game.set_physics_process(false)
	await snap("range")
	game.extractions = 0
	game.begin()
	game.set_physics_process(false)
	game.set_process(false)
	game.set_process_input(false)
	game.point_at(root.canvas_transform*game.enemies[0].pos)
	game.stage.queue_redraw()
	game.hud.queue_redraw()
	await snap("raid")
	game.pos = Vector2(1448,890)
	game.update_view(0)
	var enemy = game.enemies[5]
	enemy.windup = .3
	enemy.attack_angle = enemy.pos.angle_to_point(game.pos)
	enemy.memory = 3
	enemy.facing = enemy.attack_angle
	game.point_at(root.canvas_transform*enemy.pos)
	game.fire()
	game.stage.queue_redraw()
	game.hud.queue_redraw()
	await snap("shot")
	game.map_open = true
	game.hud.queue_redraw()
	await snap("map")
	game.map_open = false
	game.pos = game.evac
	game.update_view(0)
	game.cargo.append(game.cases[0].item)
	game.haul = game.cargo[0][1]
	game.stage.reset()
	game.extraction = 2.2
	game.stage.queue_redraw()
	game.hud.queue_redraw()
	await snap("exit")
	game.finish("KILLED IN ACTION")
	await snap("report")
	# An isolated loadout exercises paid items without saving purchases.
	game.set_screen("menu")
	game.credits = 20000
	game.armory.read(ConfigFile.new())
	game.action("armory")
	for pick in [[0,5],[0,7],[2,0]]:
		game.action("tab/"+str(pick[0]))
		game.action("select/"+str(pick[1]))
		game.action("purchase")
	game.action("tab/0")
	game.action("select/5")
	game.hud.queue_redraw()
	await snap("equipped")
	game.begin()
	game.tick(1.0/120,Vector2.ZERO,false,false)
	game.point_at(root.canvas_transform*game.enemies[0].pos)
	game.fire()
	game.stage.queue_redraw()
	game.hud.queue_redraw()
	await snap("rail")
	game.armory.read(ConfigFile.new())
	var viewpoints := [Vector2(650,762),Vector2(868,1350),Vector2(1920,1220)]
	for i in range(1,4):
		game.extractions = i
		game.begin()
		var key: String = game.yard.layout.name.to_snake_case()
		game.point_at(root.canvas_transform*game.enemies[1 if game.boss else 0].pos)
		game.stage.queue_redraw()
		game.hud.queue_redraw()
		await snap(key)
		game.map_open = true
		game.hud.queue_redraw()
		await snap(key+"_map")
		game.map_open = false
		game.pos = viewpoints[i-1]
		game.remaining -= 18
		game.update_view(0)
		var target = game.enemies[0]
		for foe in game.enemies:
			if foe.pos.distance_to(game.pos)<target.pos.distance_to(game.pos) and game.yard.clear(game.pos,foe.pos):
				target = foe
		target.memory = 3
		target.facing = target.pos.angle_to_point(game.pos)
		game.point_at(root.canvas_transform*target.pos)
		game.fire()
		game.stage.queue_redraw()
		game.hud.queue_redraw()
		await snap(key+"_action")
	game.set_screen("menu")
	game.extractions = 2
	game.action("intel")
	game.hud.queue_redraw()
	await snap("active_boss")
	for kind in range(3,9):
		game.action("enemy/"+str(kind))
		game.action("practice")
		var target = game.enemies[0]
		target.prepare(game)
		target.windup = .24
		game.point_at(root.canvas_transform*target.pos)
		game.stage.queue_redraw()
		game.hud.queue_redraw()
		await snap("practice"+str(kind))
		game.leave_raid()
	game.begin()
	game.map_open = true
	game.stage.queue_redraw()
	game.hud.queue_redraw()
	await snap("hunt_map")
	game.map_open = false
	game.boss.hp = 1
	game.pos = game.boss.pos-Vector2(150,0)
	game.aim = Vector2.RIGHT
	game.fire()
	game.haul = 820
	game.finish("EXTRACTED")
	game.hud.queue_redraw()
	await snap("hunt_report")
	game.queue_free()
	await process_frame
	await create_timer(.15).timeout
	quit()
