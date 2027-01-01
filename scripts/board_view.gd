class_name BoardView
extends Node3D
## Draws a Sim: tiles, knight, move markers and effects. Also turns screen points into tiles.

const FACES := [
	preload("res://assets/tiles/one.png"), preload("res://assets/tiles/two.png"),
	preload("res://assets/tiles/three.png"), preload("res://assets/tiles/four.png"),
	preload("res://assets/tiles/five.png"), preload("res://assets/tiles/bomb.png"),
	preload("res://assets/tiles/teleport.png"),
]
const SIDES := [
	Color("1f8a3b"), Color("1f8ba3"), Color("a82a24"), Color("93318f"),
	Color("b88a0a"), Color("b35a10"), Color("3b2f78"),
]
const MARKER := preload("res://assets/marker.png")
const DEEP := Color("0a262b")
const HEAD := [
	Vector2(-.52, 0), Vector2(.5, 0), Vector2(.46, .3), Vector2(.3, .62), Vector2(.34, .86),
	Vector2(.62, .74), Vector2(.86, .8), Vector2(.92, 1.02), Vector2(.66, 1.34), Vector2(.4, 1.62),
	Vector2(.3, 1.92), Vector2(.1, 1.68), Vector2(-.2, 1.52), Vector2(-.46, 1.16), Vector2(-.58, .66),
]
const MANE := [
	Vector2(-.66, .3), Vector2(-.5, .3), Vector2(-.36, 1.16), Vector2(-.1, 1.5), Vector2(.12, 1.7),
	Vector2(.22, 2.02), Vector2(-.02, 1.88), Vector2(-.34, 1.68), Vector2(-.62, 1.26), Vector2(-.74, .7),
]

var sim: Sim
var show_markers := true
var camera := Camera3D.new()
var _tiles: Array[MeshInstance3D] = []
var _tops: Array[StandardMaterial3D] = []
var _sides: Array[StandardMaterial3D] = []
var _markers: Array[MeshInstance3D] = []
var _knight := Node3D.new()
var _head := Node3D.new()
var _heading := 0.0
var _facing := 1.0
var _time := 0.0


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = DEEP
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfe8ee")
	env.ambient_light_energy = 0.4
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -35, 0)
	sun.light_energy = 0.55
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	camera.fov = 41.0
	camera.position = Vector3(0, 26.5, 11.8)
	add_child(camera)
	camera.look_at(Vector3(0, 0, 0.5))
	_build_tiles()
	_build_knight()


func _build_tiles() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(2.2, 0.5, 2.2)
	var top := PlaneMesh.new()
	top.size = Vector2(2.2, 2.2)
	var ring := PlaneMesh.new()
	ring.size = Vector2(2.5, 2.5)
	for t in 64:
		var side := StandardMaterial3D.new()
		var body := MeshInstance3D.new()
		body.mesh = box
		body.material_override = side
		var face_material := StandardMaterial3D.new()
		face_material.roughness = 0.6
		var lid := MeshInstance3D.new()
		lid.mesh = top
		lid.material_override = face_material
		lid.position.y = 0.256
		body.add_child(lid)
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.albedo_texture = MARKER
		var marker := MeshInstance3D.new()
		marker.mesh = ring
		marker.material_override = glow
		marker.position.y = 0.3
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.visible = false
		body.add_child(marker)
		add_child(body)
		_tiles.append(body)
		_tops.append(face_material)
		_sides.append(side)
		_markers.append(marker)


func _build_knight() -> void:
	var ebony := StandardMaterial3D.new()
	ebony.albedo_color = Color("34344a")
	ebony.roughness = 0.4
	ebony.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("ffcf33")
	gold.cull_mode = BaseMaterial3D.CULL_DISABLED
	var y := 0.0
	for part: Array in [[0.82, 0.86, 0.22], [0.66, 0.78, 0.16], [0.56, 0.62, 0.14]]:
		var disc := CylinderMesh.new()
		disc.top_radius = part[0]
		disc.bottom_radius = part[1]
		disc.height = part[2]
		_add_part(_knight, disc, gold if y == 0.0 else ebony, Vector3(0, y + part[2] * 0.5, 0))
		y += part[2]
	# The board is seen from above, so the head leans back to show its profile.
	_head.position.y = y
	_head.rotation.x = deg_to_rad(-48)
	_knight.add_child(_head)
	_add_part(_head, _extrude(HEAD, 0.5), ebony, Vector3.ZERO)
	_add_part(_head, _extrude(MANE, 0.3), gold, Vector3.ZERO)
	var eye := SphereMesh.new()
	eye.radius = 0.09
	eye.height = 0.18
	for z: float in [-0.25, 0.25]:
		_add_part(_head, eye, gold, Vector3(0.36, 1.3, z))
	_knight.scale = Vector3.ONE * 1.1
	add_child(_knight)


func _add_part(parent: Node3D, mesh: Mesh, material: Material, at: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	parent.add_child(node)


static func _extrude(outline: Array, depth: float) -> ArrayMesh:
	var points := PackedVector2Array(outline)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := depth * 0.5
	var order := Geometry2D.triangulate_polygon(points)
	for side: float in [1.0, -1.0]:
		for i in range(0, order.size(), 3):
			var tri := [points[order[i]], points[order[i + 1]], points[order[i + 2]]]
			var clockwise: bool = (tri[1] - tri[0]).cross(tri[2] - tri[0]) < 0.0
			if clockwise != (side > 0.0):
				tri.reverse()
			for p: Vector2 in tri:
				st.set_normal(Vector3(0, 0, side))
				st.add_vertex(Vector3(p.x, p.y, half * side))
	var area := 0.0
	for i in points.size():
		area += points[i].cross(points[(i + 1) % points.size()])
	if area < 0.0:
		points.reverse()
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var normal := Vector3(b.y - a.y, a.x - b.x, 0).normalized()
		var quad := [Vector3(a.x, a.y, half), Vector3(a.x, a.y, -half), Vector3(b.x, b.y, -half), Vector3(b.x, b.y, half)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(normal)
			st.add_vertex(quad[k])
	return st.commit()


func show_sim(new_sim: Sim) -> void:
	sim = new_sim
	refresh_faces()
	sim.jumped.connect(_on_jumped)
	sim.leveled_up.connect(func(_l: int) -> void: refresh_faces())
	sim.bombed.connect(_on_bombed)
	sim.scored.connect(_on_scored)
	sim.teleported.connect(_on_teleported)


func refresh_faces() -> void:
	for t in 64:
		_tops[t].albedo_texture = FACES[sim.kind[t]]


func _process(delta: float) -> void:
	if sim == null:
		return
	_time += delta
	var legal := sim.legal_targets() if show_markers and sim.hints() and sim.phase == Sim.Phase.IDLE else ([] as Array[int])
	for t in 64:
		var xz := Sim.tile_xz(t)
		var y := sim.tile_y[t]
		_tiles[t].position = Vector3(xz.x, y, xz.y)
		_tiles[t].visible = y > Sim.TILE_GONE
		var fade := clampf(-y / 13.0, 0.0, 1.0)
		_tops[t].albedo_color = Color.WHITE.lerp(Color(0.05, 0.14, 0.16), fade)
		_sides[t].albedo_color = (SIDES[sim.kind[t]] as Color).lerp(DEEP, fade)
		_markers[t].visible = legal.has(t)
		if _markers[t].visible:
			var pulse := 0.88 + 0.12 * sin(_time * 6.0)
			(_markers[t].material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, pulse)
	_knight.position = sim.pos - Vector3(0, 1.45, 0)
	_knight.rotation.y = lerp_angle(_knight.rotation.y, _heading, 1.0 - exp(-10.0 * delta))
	var lean := clampf((sim.pos.y - 2.0) / 5.0, 0.0, 1.0) if sim.phase != Sim.Phase.OVER else 0.0
	_head.rotation.z = lerpf(_head.rotation.z, lean * 0.3 * _facing, 1.0 - exp(-10.0 * delta))
	_head.scale.x = lerpf(_head.scale.x, _facing, 1.0 - exp(-14.0 * delta))
	if absf(_head.scale.x) < 0.05:
		_head.scale.x = 0.05 * _facing


## Topmost tile under a screen point, or -1.
func tile_at(screen: Vector2) -> int:
	var origin := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var best := -1
	var nearest := INF
	for t in 64:
		var top := sim.tile_y[t] + 0.25
		if sim.tile_y[t] <= Sim.TILE_REACHABLE or absf(dir.y) < 0.001:
			continue
		var distance := (top - origin.y) / dir.y
		var hit := origin + dir * distance
		var xz := Sim.tile_xz(t)
		if distance > 0.0 and distance < nearest and absf(hit.x - xz.x) < 1.25 and absf(hit.z - xz.y) < 1.25:
			nearest = distance
			best = t
	return best


func _on_jumped(from: int, to: int) -> void:
	var d := Sim.tile_xz(to) - Sim.tile_xz(from)
	_facing = signf(d.x)
	_heading = clampf(-d.y * _facing / 5.0, -1.0, 1.0) * 0.35


func _on_scored(tile: int, points: int) -> void:
	var label := Label3D.new()
	label.text = "+%d" % points
	label.font_size = 160
	label.outline_size = 40
	label.pixel_size = 0.012
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	var xz := Sim.tile_xz(tile)
	label.position = Vector3(xz.x, 1.5, xz.y)
	add_child(label)
	var tween := create_tween().set_parallel()
	tween.tween_property(label, "position:y", 5.0, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.5)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.4).set_delay(0.5)
	tween.chain().tween_callback(label.queue_free)


func _on_bombed(tile: int) -> void:
	_burst(tile, Color("ff9a3c"), 40, 9.0)


func _on_teleported(from: int, to: int) -> void:
	_burst(from, Color("b9acff"), 24, 5.0)
	_burst(to, Color("b9acff"), 24, 5.0)


func _burst(tile: int, color: Color, amount: int, power: float) -> void:
	var bits := CPUParticles3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * 0.22
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cube.material = paint
	bits.mesh = cube
	bits.amount = amount
	bits.one_shot = true
	bits.explosiveness = 1.0
	bits.lifetime = 0.8
	bits.direction = Vector3.UP
	bits.spread = 75.0
	bits.initial_velocity_min = power * 0.4
	bits.initial_velocity_max = power
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	bits.scale_amount_curve = shrink
	var xz := Sim.tile_xz(tile)
	bits.position = Vector3(xz.x, sim.tile_y[tile] + 0.5, xz.y)
	add_child(bits)
	bits.emitting = true
	bits.finished.connect(bits.queue_free)
