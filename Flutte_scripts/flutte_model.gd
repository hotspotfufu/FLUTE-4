extends Node3D
## FLUTTE in 3D.
##
## Loads flutte_3d.glb (the Higgsfield model with 9 animations, tail bones and
## a hat bone added) and drives it from flutte_player.gd every frame:
##   * picks the right animation (idle, walk, run, jump, swim, attack, hurt,
##     ko, victory) and blends between them
##   * plays them faster than real life for snappy, cartoony timing
##   * turns him smoothly to face left / right (always showing a bit of face)
##   * squash & stretch from the feet (the numbers come from the player script)
##   * a springy tail that swings, lags behind and flares out in the tail spin
##   * a hat that bounces when he jumps and lands
##   * a bamboo staff that appears in his paw for each swing
## If the model can't be loaded, `ok` stays false and the game keeps the 2D Flutte.

const MODEL_FILE := "flutte_3d.glb"
const MODEL_SCALE := 2.04         # 1 m model -> about the same height as 2D Flutte
const FACE_YAW := 68.0            # degrees: side-on, turned a little toward the camera
const TURN_SPEED := 16.0
const BLEND := 0.12
const STAFF_DIR := Vector3(0.0, 1.0, 0.0)      # along the paw, like a sword blade
const STAFF_PALM := Vector3(0.0, 0.0, 0.0)

## [animation, start, end, speed] - the parts of each clip the game uses
const JUMP_SEC := ["jump", 0.40, 1.00, 1.5]
const FALL_SEC := ["jump", 0.78, 1.00, 1.0]
const ATTACK_SEC := ["attack", 0.32, 1.05, 2.6]
const HURT_SEC := ["hurt", 1.45, 2.35, 1.6]
const KO_SEC := ["ko", 0.0, 2.95, 1.6]

var ok := false
var _root: Node3D
var _ap: AnimationPlayer
var _skel: Skeleton3D
var _mat: StandardMaterial3D
var _staff: Node3D
var _cur := ""
var _once := ""            # name of the one-shot section that is playing
var _once_left := 0.0
var _yaw := 0.0
var _time := 0.0
var _was_floor := true
var _vy_prev := 0.0
var _celebrate := false

var _tail: Array[int] = []
var _tail_rest: Array[Quaternion] = []
var _hat := -1
var _hat_rest := Transform3D.IDENTITY
var _side := 0.0
var _side_v := 0.0
var _lift := 0.0
var _lift_v := 0.0
var _hat_y := 0.0
var _hat_yv := 0.0
var _hat_tilt := 0.0
var _hat_tv := 0.0


func setup(dir: String) -> void:
	var path := dir + "/" + MODEL_FILE
	if not ResourceLoader.exists(path):
		return
	var res = load(path)
	if not (res is PackedScene):
		return
	_root = (res as PackedScene).instantiate()
	add_child(_root)
	_ap = _find(_root, "AnimationPlayer") as AnimationPlayer
	_skel = _find(_root, "Skeleton3D") as Skeleton3D
	if _ap == null or _skel == null:
		_root.queue_free()
		return
	for n in ["idle", "walk", "run", "swim", "victory"]:
		if _ap.has_animation(n):
			_ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	for n in ["Tail1", "Tail2", "Tail3"]:
		var i := _skel.find_bone(n)
		if i >= 0:
			_tail.append(i)
			_tail_rest.append(_skel.get_bone_rest(i).basis.get_rotation_quaternion())
	_hat = _skel.find_bone("Hat")
	if _hat >= 0:
		_hat_rest = _skel.get_bone_rest(_hat)
	_make_material()
	_make_staff()
	_root.scale = Vector3.ONE * MODEL_SCALE
	_yaw = deg_to_rad(FACE_YAW)
	_loop("idle", 1.0)
	ok = true


func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var f := _find(c, cls)
		if f:
			return f
	return null


## soft, smooth shading (like a vinyl toy) so he sits nicely on the painted backgrounds
func _make_material() -> void:
	var mi := _find(_root, "MeshInstance3D") as MeshInstance3D
	if mi == null or mi.mesh == null:
		return
	var tex: Texture2D = null
	var src := mi.get_active_material(0)
	if src is BaseMaterial3D:
		tex = (src as BaseMaterial3D).albedo_texture
	_mat = StandardMaterial3D.new()
	_mat.albedo_texture = tex
	_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	_mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_mat.roughness = 0.75
	_mat.rim_enabled = true
	_mat.rim = 0.25
	_mat.rim_tint = 0.5
	for s in mi.mesh.get_surface_count():
		mi.set_surface_override_material(s, _mat)


## a bamboo staff held in his right paw, only shown while he swings
func _make_staff() -> void:
	var b := _skel.find_bone("RightHand")
	if b < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = "RightHand"
	_skel.add_child(att)
	_staff = Node3D.new()
	att.add_child(_staff)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.9          # the skeleton works in centimetres (Flutte is 100 cm tall)
	cyl.bottom_radius = 1.9
	cyl.height = 56.0
	cyl.radial_segments = 10
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.48, 0.72, 0.22)
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.roughness = 0.7
	cyl.material = m
	var mesh := MeshInstance3D.new()
	mesh.mesh = cyl
	# lies across the fist, pointing forward from his paw (directions in the paw
	# bone's own space, measured from the model's T-pose)
	var fwd := STAFF_DIR.normalized()
	mesh.transform = Transform3D(Basis(Quaternion(Vector3.UP, fwd)), fwd * 13.0 + STAFF_PALM)
	_staff.add_child(mesh)
	for k in 3:   # bamboo rings
		var ring := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 1.75
		t.outer_radius = 2.4
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.36, 0.55, 0.14)
		t.material = rm
		ring.mesh = t
		ring.position = Vector3(0, -18.0 + k * 18.0, 0)
		mesh.add_child(ring)
	_staff.visible = false


# ---------------------------------------------------------------- playback
func _loop(n: String, speed: float) -> void:
	if not _ap.has_animation(n):
		return
	if _cur != n or not _ap.is_playing():
		_ap.play(n, BLEND)
		_cur = n
	# keep the clip's speed in step with how fast he moves
	_ap.speed_scale = speed


func _section(sec: Array, lock: bool = true) -> void:
	var n: String = sec[0]
	if not _ap.has_animation(n):
		return
	_ap.speed_scale = 1.0
	_ap.play_section(n, float(sec[1]), float(sec[2]), 0.06, float(sec[3]))
	_cur = n + "#"
	if lock:
		_once = n
		_once_left = (float(sec[2]) - float(sec[1])) / float(sec[3])


# ---------------------------------------------------------------- events from the player
func on_jump() -> void:
	if ok:
		_section(JUMP_SEC, false)
		_hat_yv -= 55.0
		_lift_v -= 6.0


func on_double_jump() -> void:
	if ok:
		_section(JUMP_SEC, false)
		_hat_yv -= 65.0
		_lift_v -= 8.0


func on_swing() -> void:
	if ok:
		_section(ATTACK_SEC)
		if _staff:
			_staff.visible = true


func on_hurt() -> void:
	if ok and _once != "ko":
		_section(HURT_SEC)
		if _staff:
			_staff.visible = false


func on_ko() -> void:
	if ok:
		_section(KO_SEC)
		_once_left = 99.0
		if _staff:
			_staff.visible = false


func celebrate(on: bool) -> void:
	_celebrate = on


func set_tint(c: Color) -> void:
	if _mat:
		_mat.albedo_color = c


# ---------------------------------------------------------------- every frame
func update(delta: float, pl: CharacterBody3D, squash: Vector2, water: bool, spinning: bool, knocked_out: bool) -> void:
	if not ok:
		return
	_time += delta
	var on_floor := pl.is_on_floor()
	var vx := pl.velocity.x
	var vy := pl.velocity.y
	var speed := absf(vx)
	var facing := int(pl.get("facing"))
	var walk_speed := float(pl.get("walk_speed"))
	var run_speed := float(pl.get("run_speed"))

	# --- which animation
	if _once == "ko" and not knocked_out:
		_once = ""
		_once_left = 0.0
		_cur = ""
	elif _once_left > 0.0 and _once != "ko":
		_once_left -= delta
		if _once_left <= 0.0:
			_once = ""
			_cur = ""
			if _staff:
				_staff.visible = false
	if knocked_out:
		if _once != "ko":
			on_ko()
	elif _once == "":
		if _celebrate:
			_loop("victory", 1.3)
		elif water and not on_floor:
			_loop("swim", 1.2 + speed * 0.08)
		elif not on_floor:
			# walked off a ledge: drop into the falling pose
			if _was_floor and vy <= 0.0 and not _cur.begins_with("jump"):
				_section(FALL_SEC, false)
		elif speed > 0.3:
			if speed > walk_speed + 0.4:
				_loop("run", clampf(speed / run_speed, 0.7, 1.25) * 1.1)
			else:
				_loop("walk", clampf(speed / walk_speed, 0.5, 1.2) * 2.3)
		else:
			_loop("idle", 1.25)
	if on_floor and not _was_floor:
		_hat_yv += 95.0 * clampf(-_vy_prev / 12.0, 0.3, 1.0)    # hat thumps down on landing
		_lift_v += 5.0
		if _cur.begins_with("jump"):
			_cur = ""      # let the ground animations take over
	_was_floor = on_floor
	_vy_prev = vy

	# --- face left / right
	var target := deg_to_rad(FACE_YAW) * float(facing)
	if knocked_out:
		target = 0.0
	_yaw = lerp_angle(_yaw, target, minf(1.0, delta * TURN_SPEED))
	_root.rotation.y = _yaw

	# --- squash & stretch from the feet
	_root.scale = Vector3(squash.x, squash.y, squash.x) * MODEL_SCALE

	_update_tail(delta, vy, spinning, speed)
	_update_hat(delta, speed)


func _spring(x: float, v: float, target: float, k: float, damp: float, delta: float) -> Vector2:
	v += (target - x) * k * delta
	v *= exp(-damp * delta)
	x += v * delta
	return Vector2(x, v)


func _update_tail(delta: float, vy: float, spinning: bool, speed: float) -> void:
	if _tail.is_empty():
		return
	# side to side: a lazy sway, swinging out behind him when he runs
	var run := clampf(speed / 7.0, 0.0, 1.0)
	var side_t := sin(_time * 2.3) * 0.16 + 0.3 * run + sin(_time * 9.0) * 0.12 * run
	# up / down: flicks up when he falls, flares straight out in the tail spin
	var lift_t := clampf(-vy * 0.03, -0.25, 0.4)
	if spinning:
		lift_t = 0.75
		side_t = 0.0
	var a := _spring(_side, _side_v, side_t, 90.0, 7.0, delta)
	_side = a.x
	_side_v = a.y
	var b := _spring(_lift, _lift_v, lift_t, 110.0, 8.0, delta)
	_lift = b.x
	_lift_v = b.y
	var share := [0.45, 0.75, 1.0]
	for k in _tail.size():
		var q := Quaternion(Vector3.UP, _side * share[k]) * Quaternion(Vector3.BACK, _lift * share[k])
		_skel.set_bone_pose_rotation(_tail[k], _tail_rest[k] * q)


func _update_hat(delta: float, speed: float) -> void:
	if _hat < 0:
		return
	var a := _spring(_hat_y, _hat_yv, 0.0, 260.0, 11.0, delta)
	_hat_y = clampf(a.x, -5.5, 5.5)
	_hat_yv = a.y
	var b := _spring(_hat_tilt, _hat_tv, -0.1 * clampf(speed / 7.0, 0.0, 1.0), 140.0, 9.0, delta)
	_hat_tilt = b.x
	_hat_tv = b.y
	_skel.set_bone_pose_position(_hat, _hat_rest.origin + Vector3(0, -_hat_y, 0))
	_skel.set_bone_pose_rotation(_hat, _hat_rest.basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, _hat_tilt))
