extends SceneTree
## Backpack check in the engine: every character with a backpack x poses, side and front-3/4 views, one picture per view.
## godot --path . -s tools/bag_shots.gd   -> renders/bagcheck/godot_side.png, godot_front.png

const WHO = {
	"courier_m": ["idle", "walk", "run", "climb_stairs", "ride_bike", "ride_scooter", "sit", "phone_check", "celebrate"],
	"courier_f": ["idle", "walk", "run", "climb_stairs", "ride_bike", "ride_scooter", "sit", "phone_check", "celebrate"],
	"mentor": ["idle", "sip_coffee", "talk", "laugh", "point", "phone_call"],
	"student": ["idle", "walk", "sit", "phone_check", "phone_call", "talk", "photo", "run"],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1900, 1000)
	var w = Node3D.new()
	root.add_child(w)
	var we = WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color("#d9dde2")
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color.WHITE
	we.environment.ambient_light_energy = 0.55
	w.add_child(we)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	w.add_child(sun)
	var nodes = []
	var row = 0
	for who in WHO:
		var col = 0
		for an in WHO[who]:
			var n: Node3D = load("res://assets/characters/%s.gltf" % who).instantiate()
			for a in n.find_children("ACC_*", "", true, false) + n.find_children("HELD_*", "", true, false):
				a.visible = String(a.name) == "ACC_bag"
			n.position = Vector3(col * 1.55, -row * 2.05, 0)
			w.add_child(n)
			var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
			ap.play(an)
			ap.seek(ap.current_animation_length * 0.3, true)
			ap.pause()
			nodes.append(n)
			col += 1
		row += 1
	var cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 8.3
	cam.position = Vector3(6.2, -2.15, 12)
	w.add_child(cam)
	cam.current = true
	for v in [["side", 90.0], ["front", 35.0], ["back", 145.0]]:
		for n in nodes:
			n.rotation_degrees.y = v[1]
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://renders/bagcheck/godot_%s.png" % v[0])
	print("BAG SHOTS DONE")
	quit()
