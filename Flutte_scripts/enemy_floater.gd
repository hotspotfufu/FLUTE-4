extends "flutte_enemy_base.gd"
## Shellfin. A little flying shell that hovers in place (in the air or under
## water). When Flutte comes near it glows gold for a moment, then DASHES
## straight at where he was - move out of the way, then hit it. Takes 2 hits.

enum S { HOVER, AIM, DASH, RETURN, HURT, DEFEAT }

@export var sight := 6.5
@export var dash_speed := 8.5
@export var dash_time := 0.6
@export var damage := 10
## the dash never leaves this box (set by the level)
@export var bound_min := Vector2(-100, -100)
@export var bound_max := Vector2(100, 100)

var home := Vector3.ZERO
var _s := S.HOVER
var _t := 0.0
var _cooldown := 1.0
var _hit_done := false
var _dash_dir := Vector2.RIGHT
var _phase := 0.0
var _vel := Vector2.ZERO

## 3D Shellfin (floater_3d.glb). If the file is missing, the 2D sprite is used.
const MODEL_FILE := "floater_3d.glb"
const MODEL_WIDTH := 1.45         # metres from fin tip to fin tip
var _model: Node3D
var _mat: StandardMaterial3D
var _yaw := 0.0
var _tumble := 0.0


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4      # "Enemies" (so all of Flutte's attacks reach it)
	collision_mask = 0       # flies through everything
	hp = 2
	home = global_position
	_phase = randf() * TAU
	_cooldown = randf_range(1.0, 2.2)
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.5
	col.shape = sph
	add_child(col)
	shadow_size = 0.9
	setup_sprite("enemy_floater.png", Vector2i(244, 236), 8, 0.95, 95.0)
	_sprite.position.y = 0.0          # the body sits in the middle of its cell
	add_anim("idle", [0, 1, 2], 5.0)
	add_anim("move", [3, 4, 5, 6], 10.0)
	add_anim("aim", [11, 12, 13, 12], 12.0)
	add_anim("dash", [8, 9, 10, 10], 10.0, false)
	add_anim("hurt", [15, 16, 17, 18], 12.0, false)
	add_anim("defeat", [19, 20, 21, 22], 5.0, false)
	play("idle")
	_setup_model()


func _setup_model() -> void:
	var path := _dir + "/" + MODEL_FILE
	if not ResourceLoader.exists(path):
		return
	var res = load(path)
	if not (res is PackedScene):
		return
	var root: Node3D = (res as PackedScene).instantiate()
	_model = Node3D.new()
	_model.add_child(root)
	root.scale = Vector3.ONE * (MODEL_WIDTH / 1.9)      # the model is 1.9 m across
	add_child(_model)
	var mi := _find_mesh(root)
	if mi and mi.mesh:
		var src := mi.get_active_material(0)
		_mat = StandardMaterial3D.new()
		if src is BaseMaterial3D:
			_mat.albedo_texture = (src as BaseMaterial3D).albedo_texture
		_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		_mat.roughness = 0.6
		_mat.rim_enabled = true
		_mat.rim = 0.25
		_mat.emission_enabled = true
		_mat.emission = Color(1.0, 0.8, 0.2)
		_mat.emission_energy_multiplier = 0.0
		for i in mi.mesh.get_surface_count():
			mi.set_surface_override_material(i, _mat)
	_sprite.visible = false
	_yaw = deg_to_rad(70.0) * float(facing)


func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var f := _find_mesh(c)
		if f:
			return f
	return null


## hover, wind-up glow, dash stretch, hit squash and defeat tumble - all in code
func _update_model(delta: float) -> void:
	if _model == null:
		return
	var face := deg_to_rad(70.0) * float(facing)       # nose toward where it looks, turned a bit to the camera
	_yaw = lerp_angle(_yaw, face, minf(1.0, delta * 10.0))
	var bob := sin(_phase * 3.2) * 0.07
	var pitch := 0.0
	var roll := sin(_phase * 1.7) * 0.08
	var sc := Vector3.ONE
	var glow := 0.0
	match _s:
		S.HOVER, S.RETURN:
			# fins flap: a soft squash in time with the bob
			var f := sin(_phase * 6.4) * 0.04
			sc = Vector3(1.0 + f, 1.0 - f, 1.0)
		S.AIM:
			glow = 0.6 + 0.4 * sin(_t * 30.0)
			var k := clampf(_t / 0.55, 0.0, 1.0)
			sc = Vector3(1.0 + 0.15 * k, 1.0 - 0.15 * k, 1.0 - 0.1 * k)   # crouches before the dash
			roll = sin(_t * 60.0) * 0.12
			bob = 0.0
		S.DASH:
			glow = 0.5
			sc = Vector3(0.85, 0.85, 1.35)                          # stretched along the dash
			pitch = -_dash_dir.y * 0.6
			bob = 0.0
		S.HURT:
			var w := 1.0 - clampf(_t / 0.4, 0.0, 1.0)
			sc = Vector3(1.0 + 0.25 * w, 1.0 - 0.25 * w, 1.0 + 0.25 * w)
			roll = sin(_t * 40.0) * 0.4 * w
		S.DEFEAT:
			_tumble += delta * 9.0
			roll = _tumble
			bob = 0.0
	_model.position = Vector3(0, bob, 0)
	_model.rotation = Vector3(pitch, _yaw, roll)
	_model.scale = sc
	if _mat:
		var tint := _sprite.modulate                 # red flash when hit (set by the base script)
		_mat.albedo_color = Color(tint.r, tint.g, tint.b)
		_mat.emission_energy_multiplier = glow
		if _s == S.DEFEAT and _t > 1.0:
			_model.scale = sc * maxf(0.01, 1.0 - (_t - 1.0) * 2.0)   # shrinks away


func _physics_process(delta: float) -> void:
	var p := player()
	var to := Vector2.ZERO
	if p:
		to = Vector2(p.global_position.x - global_position.x, p.global_position.y + 0.9 - global_position.y)
	_t += delta
	_phase += delta
	_cooldown -= delta

	match _s:
		S.HOVER:
			play("idle")
			var target := Vector2(home.x + sin(_phase * 0.7) * 1.1, home.y + sin(_phase * 1.9) * 0.3)
			_vel = _vel.lerp((target - Vector2(global_position.x, global_position.y)) * 2.0, minf(1.0, delta * 4.0))
			if p:
				facing = 1 if to.x > 0.0 else -1
				if to.length() < sight and _cooldown <= 0.0:
					_go(S.AIM)
		S.AIM:
			play("aim")
			_vel = _vel.lerp(Vector2.ZERO, minf(1.0, delta * 8.0))
			_sprite.position.x = sin(_t * 60.0) * 0.03
			if p:
				facing = 1 if to.x > 0.0 else -1
			if _t > 0.55:
				_sprite.position.x = 0.0
				_dash_dir = to.normalized() if to.length() > 0.1 else Vector2(float(facing), 0.0)
				facing = 1 if _dash_dir.x >= 0.0 else -1
				_go(S.DASH)
		S.DASH:
			play("dash")
			_vel = _dash_dir * dash_speed
			if p and not _hit_done and to.length() < 1.0:
				_hit_done = true
				if p.has_method("take_damage"):
					p.call("take_damage", damage, self)
				_vel = -_dash_dir * 3.0
				_go(S.RETURN)
			elif _t > dash_time:
				_go(S.RETURN)
		S.RETURN:
			play("move")
			var back := Vector2(home.x - global_position.x, home.y - global_position.y)
			if back.length() < 0.4 or _t > 3.0:
				_cooldown = randf_range(1.2, 2.4)
				_go(S.HOVER)
			else:
				_vel = _vel.lerp(back.normalized() * 3.2, minf(1.0, delta * 5.0))
				facing = 1 if back.x > 0.0 else -1
		S.HURT:
			play("hurt")
			_vel = _vel.lerp(Vector2.ZERO, minf(1.0, delta * 5.0))
			if _t > 0.4:
				_go(S.RETURN)
		S.DEFEAT:
			play("defeat")
			_vel.x = move_toward(_vel.x, 0.0, 4.0 * delta)
			_vel.y = maxf(_vel.y - 14.0 * delta, -7.0)
			if _t > 1.5:
				queue_free()

	global_position += Vector3(_vel.x, _vel.y, 0.0) * delta
	if not dead:
		global_position.x = clampf(global_position.x, bound_min.x, bound_max.x)
		global_position.y = clampf(global_position.y, bound_min.y, bound_max.y)
	global_position.z = 0.0
	tick_anim(delta)
	_update_model(delta)
	if _s == S.DEFEAT and _t > 1.0:
		_sprite.modulate.a = maxf(0.0, 1.0 - (_t - 1.0) * 2.0)


func _go(s: S) -> void:
	_s = s
	_t = 0.0
	_hit_done = false
	if s == S.DASH:
		play("dash", true)


## Flutte's staff, tail spin, energy ball and fireworks all call this
func take_hit(amount: int, from: Node = null) -> void:
	if dead:
		return
	hp -= amount
	flash()
	_sprite.position.x = 0.0
	var away := 1.0
	if from is Node3D:
		away = signf(global_position.x - (from as Node3D).global_position.x)
		if away == 0.0:
			away = 1.0
	burst(global_position + Vector3(0, 0, 0.2), Color(1.0, 0.95, 0.6), 10, 3.0, 0.1)
	if hp <= 0:
		dead = true
		collision_layer = 0
		_vel = Vector2(away * 3.5, 4.0)
		_go(S.DEFEAT)
		play("defeat", true)
		burst(global_position + Vector3(0, 0, 0.2), Color(1.0, 0.8, 0.25), 16, 4.0, 0.14)
		spawn_bamboo(2)
		defeated.emit(self)
		get_tree().call_group("flutte_director", "on_enemy_defeated", self)
	else:
		_vel = Vector2(away * 5.0, 1.5)
		_cooldown = maxf(_cooldown, 0.8)
		_go(S.HURT)
		play("hurt", true)
