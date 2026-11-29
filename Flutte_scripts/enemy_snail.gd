extends "flutte_enemy_base.gd"
## Snail (replaces the old Shroomling mushrooms).
## Crawls slowly back and forth on its platform. When Flutte is close in front of
## it, it SOMETIMES pulls into its shell and rolls at him (with a trail of dust),
## then pops back out and rests before it can roll again.
##   * stomp it or hit it twice to beat it
##   * while it rolls it is shell-protected: stomps just bounce Flutte off,
##     and hits glance off - jump over it instead!

enum S { CRAWL, ROLL, REST, HURT, DEFEAT }

const MODEL := "res://enemies/snail/Snail_soft_style_rigged.glb"
const MODEL_MAP := {
	"idle": ["Idle", 0.0, -1.0, 1.0, true],
	"walk": ["Crawl", 0.0, -1.0, 1.0, true],
	"roll": ["ShellRoll", 0.0, -1.0, 1.0, false],
	"hurt": ["Hurt", 0.0, -1.0, 1.0, false],
	"defeat": ["Defeat", 0.0, -1.0, 1.0, false],
}
const ROLL_TIME := 2.0         # length of the ShellRoll animation
const ROLL_START := 0.34       # pulled into the shell
const ROLL_END := 1.6          # starts popping back out

@export var patrol_range := 1.8
@export var crawl_speed := 0.7
@export var roll_speed := 6.0
@export var sight := 5.5        # "about 4 body-lengths"
@export var roll_chance := 0.5  # each time Flutte is in front of it, the chance it rolls
@export var damage := 10

var home := Vector3.ZERO
var _model: Node3D = null
var _s := S.CRAWL
var _t := 0.0
var _cooldown := 1.0
var _think := 0.0
var _hit_done := false
var _dust: CPUParticles3D


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4      # "Enemies"
	collision_mask = 1 | 2   # "World" + "Player"
	hp = 2
	home = global_position
	facing = -1 if randf() < 0.5 else 1
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 0.95
	col.shape = cap
	col.position = Vector3(0, 0.47, 0)
	add_child(col)
	shadow_size = 1.0
	# the old mushroom pictures stay as a fallback if the 3D snail can't load
	setup_sprite("enemy_mushroom.png", Vector2i(284, 216), 8, 1.15, 110.0)
	_sprite.position.y = (216.0 * 0.5 - 30.0) * _sprite.pixel_size
	add_anim("idle", [0, 1, 2], 5.0)
	add_anim("walk", [3, 4, 5, 6, 7], 9.0)
	add_anim("roll", [8, 9, 10], 11.0)
	add_anim("hurt", [14, 15, 16, 17], 12.0, false)
	add_anim("defeat", [18, 19, 20], 6.0, false)
	play("walk")
	var m: Node3D = load(_dir + "/enemy_model3d.gd").new()
	add_child(m)
	m.call("setup", MODEL, 0.8, MODEL_MAP, 0.742)
	if bool(m.get("ok")):
		_model = m
		_sprite.visible = false
	else:
		m.queue_free()
	_build_dust()


## puffs of dust kicked up behind the shell - ONLY while it rolls
func _build_dust() -> void:
	_dust = CPUParticles3D.new()
	_dust.emitting = false
	_dust.amount = 16
	_dust.lifetime = 0.55
	_dust.local_coords = false
	_dust.direction = Vector3(0, 0.6, 0)
	_dust.spread = 40.0
	_dust.gravity = Vector3(0, 0.6, 0)
	_dust.initial_velocity_min = 0.5
	_dust.initial_velocity_max = 1.1
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(1, 1.4))
	_dust.scale_amount_curve = curve
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(0.96, 0.9, 0.8, 0.8), Color(0.96, 0.9, 0.8, 0)])
	_dust.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2(0.42, 0.42)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	var tex_path := "res://enemies/snail/dust_puff.png"
	mat.albedo_texture = load(tex_path) if ResourceLoader.exists(tex_path) else soft_texture()
	q.material = mat
	_dust.mesh = q
	_dust.position = Vector3(0, 0.15, 0.1)
	add_child(_dust)


## Flutte's stomp asks this: a rolling shell can't be stomped
func stomp_proof() -> bool:
	return _s == S.ROLL and _t > ROLL_START * 0.5 and _t < ROLL_END


func _physics_process(delta: float) -> void:
	var p := player()
	var dx := 0.0
	var dy := 0.0
	if p:
		dx = p.global_position.x - global_position.x
		dy = p.global_position.y - global_position.y
	apply_gravity(delta)
	_t += delta
	_cooldown -= delta
	_think -= delta
	_dust.emitting = false

	match _s:
		S.CRAWL:
			play("walk")
			velocity.x = facing * crawl_speed
			if absf(global_position.x - home.x) > patrol_range and signf(global_position.x - home.x) == float(facing):
				facing = -facing
			elif is_on_floor() and (not ground_ahead(0.55) or is_on_wall()):
				facing = -facing
			# Flutte close in front of it? sometimes (not every time) it rolls
			var in_front := signf(dx) == float(facing) and absf(dx) < sight and absf(dy) < 1.5
			if p and in_front and _cooldown <= 0.0 and _think <= 0.0 and is_on_floor():
				_think = 1.0
				if randf() < roll_chance:
					_go(S.ROLL)
		S.ROLL:
			play("roll")
			if _t < ROLL_START:
				velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)        # tucks in
			elif _t < ROLL_END:
				velocity.x = facing * roll_speed
				_dust.emitting = is_on_floor()
				if is_on_floor() and (is_on_wall() or not ground_ahead(0.6)):
					velocity.x = 0.0                 # never rolls off a ledge
				if p and not _hit_done and absf(dx) < 1.0 and absf(dy) < 1.0 and float(p.get("velocity").y) <= 0.5:
					_hit_done = true
					if p.has_method("take_damage"):
						p.call("take_damage", damage, self)
			else:
				velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)        # pops back out
			if _t >= ROLL_TIME:
				_cooldown = 2.0
				_go(S.REST)
		S.REST:
			play("idle")
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
			if _t > 0.6:
				home.x = global_position.x
				_go(S.CRAWL)
		S.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 18.0 * delta)
			play("hurt")
			if _t > 0.45:
				_go(S.CRAWL)
		S.DEFEAT:
			velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
			play("defeat")
			if _t > 1.5:
				queue_free()
	move(delta)
	tick_anim(delta)
	if _s == S.DEFEAT and _t > 1.1:
		_sprite.modulate.a = maxf(0.0, 1.0 - (_t - 1.1) * 2.5)
	if _model:
		_model.call("update", delta, _anim, facing, _sprite.modulate, dead)


func _go(s: S) -> void:
	_s = s
	_t = 0.0
	_hit_done = false
	if s == S.ROLL:
		play("roll", true)
		if _model:
			_model.call("restart", "roll")


## Flutte's staff, tail spin, stomp, energy ball and fireworks all call this
func take_hit(amount: int, from: Node = null) -> void:
	if dead:
		return
	if stomp_proof() and amount < 999:
		# hits glance off the spinning shell
		burst(global_position + Vector3(0, 0.6, 0.2), Color(1.0, 1.0, 0.85), 8, 3.0, 0.08)
		return
	hp -= amount
	flash()
	var away := 1.0
	if from is Node3D:
		away = signf(global_position.x - (from as Node3D).global_position.x)
		if away == 0.0:
			away = 1.0
	facing = -int(away)
	burst(global_position + Vector3(0, 0.6, 0.2), Color(1.0, 0.95, 0.6), 10, 3.0, 0.1)
	if hp <= 0:
		dead = true
		collision_layer = 0
		collision_mask = 1
		velocity = Vector3(away * 3.0, 4.0, 0)
		_go(S.DEFEAT)
		play("defeat", true)
		burst(global_position + Vector3(0, 0.6, 0.2), Color(1.0, 0.3, 0.25), 16, 4.0, 0.14)
		spawn_bamboo(2)
		defeated.emit(self)
		get_tree().call_group("flutte_director", "on_enemy_defeated", self)
	else:
		velocity.y = 2.5
		knockback(from, 4.0, 0.25)
		_go(S.HURT)
		play("hurt", true)
