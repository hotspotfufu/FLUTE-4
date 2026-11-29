extends Node3D
## A 3D body for a 2D enemy script.
##
## The enemy keeps all its logic and keeps "playing" its 2D animations by
## name (idle, walk, run, attack, hurt, defeat, block). Every frame this node
## looks at that name and plays the matching 3D animation, turns to face the
## same way, copies the red hit-flash, and squashes a little for life.
## If the model can't be loaded, `ok` stays false and the 2D sprite is kept.

## 2D animation name -> [3D clip, start, end, speed, loop]
const MAP := {
	"idle": ["idle", 0.0, -1.0, 1.25, true],
	"walk": ["walk", 0.0, -1.0, 2.2, true],
	"run": ["run", 0.0, -1.0, 1.2, true],
	"attack": ["attack", 0.32, 1.05, 2.6, false],
	"hurt": ["hurt", 1.45, 2.35, 1.6, false],
	"defeat": ["ko", 0.0, 2.95, 1.6, false],
	"block": ["attack", 0.18, 0.32, 0.8, false],      # arms up: guard pose
}
const FACE_YAW := 68.0

var ok := false
var _map := MAP.duplicate()
var _root: Node3D
var _ap: AnimationPlayer
var _mat_list: Array[StandardMaterial3D] = []
var _cur := ""
var _yaw := 0.0
var _scale := 1.0
var _t := 0.0


## extra: more 2D-name -> 3D-clip entries for this enemy (same layout as MAP)
## y_offset: for models whose origin is their middle (the new soft-style enemies),
## how far up (in model units) to lift them so their feet touch the ground
func setup(path: String, height: float, extra: Dictionary = {}, y_offset: float = 0.0) -> void:
	_map.merge(extra, true)
	if not ResourceLoader.exists(path):
		return
	var res = load(path)
	if not (res is PackedScene):
		return
	_root = (res as PackedScene).instantiate()
	add_child(_root)
	_ap = _find(_root, "AnimationPlayer") as AnimationPlayer
	if _ap == null:
		_root.queue_free()
		return
	for n in ["idle", "walk", "run"]:
		if _ap.has_animation(n):
			_ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	for key in _map:
		var e: Array = _map[key]
		if _ap.has_animation(str(e[0])):
			_ap.get_animation(str(e[0])).loop_mode = Animation.LOOP_LINEAR if bool(e[4]) else Animation.LOOP_NONE
	_scale = height          # the Higgsfield models are 1 m tall
	_root.scale = Vector3.ONE * _scale
	_root.position = Vector3(0, y_offset * _scale, 0)
	_soft_materials(_root)
	ok = true


func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var f := _find(c, cls)
		if f:
			return f
	return null


## soft, smooth "vinyl toy" shading to match 3D Flutte
func _soft_materials(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh:
			for s in mi.mesh.get_surface_count():
				var src := mi.get_active_material(s)
				if src != null and "outline" in src.resource_name.to_lower():
					continue          # keep the soft-style models' thin outline as it is
				var m := StandardMaterial3D.new()
				if src is BaseMaterial3D:
					m.albedo_texture = (src as BaseMaterial3D).albedo_texture
				m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
				m.roughness = 0.75
				m.rim_enabled = true
				m.rim = 0.25
				m.rim_tint = 0.5
				mi.set_surface_override_material(s, m)
				_mat_list.append(m)
	for c in n.get_children():
		_soft_materials(c)


func update(delta: float, anim: String, facing: int, tint: Color, dead: bool) -> void:
	if not ok:
		return
	_t += delta
	# --- animation
	if anim != _cur and _map.has(anim):
		var e: Array = _map[anim]
		var clip: String = e[0]
		if _ap.has_animation(clip):
			if bool(e[4]):
				_ap.play(clip, 0.12)
				_ap.speed_scale = float(e[3])
			else:
				_ap.speed_scale = 1.0
				var end_t: float = float(e[2]) if float(e[2]) > 0.0 else _ap.get_animation(clip).length
				_ap.play_section(clip, float(e[1]), end_t, 0.06, float(e[3]))
		_cur = anim
	# --- face left / right (turned a little toward the camera)
	var target := deg_to_rad(FACE_YAW) * float(facing)
	if dead:
		target = 0.0
	_yaw = lerp_angle(_yaw, target, minf(1.0, delta * 14.0))
	_root.rotation.y = _yaw
	# --- a little breathing squash so it never looks stiff
	var b := sin(_t * 3.0) * 0.02 if (_cur == "idle" or _cur == "block") else 0.0
	_root.scale = Vector3(1.0 + b, 1.0 - b, 1.0 + b) * _scale
	# --- red flash when hit, fade when defeated
	for m in _mat_list:
		m.albedo_color = Color(tint.r, tint.g, tint.b)
	if tint.a < 1.0:
		_root.scale = Vector3.ONE * _scale * maxf(0.01, tint.a)


## play a named entry right now (even if it is already the current one)
func restart(anim: String) -> void:
	_cur = ""
	if ok and _map.has(anim):
		update(0.0, anim, 1, Color.WHITE, false)
