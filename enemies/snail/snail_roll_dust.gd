extends Node3D
## Snail shell-roll dust. Attach to the node holding the imported Snail_soft_style_rigged.glb.
## Dust ONLY appears while the "ShellRoll" animation plays; it is off for every other animation.

@export var dust_texture: Texture2D = preload("res://flutte_assets/enemies/snail/dust_puff.png")
@onready var anim: AnimationPlayer = find_child("AnimationPlayer", true, false)
var dust: CPUParticles3D

func _ready() -> void:
	if anim.has_animation("ShellRoll"):
		anim.get_animation("ShellRoll").loop_mode = Animation.LOOP_NONE
	for a in ["Idle", "Crawl", "InShell"]:
		if anim.has_animation(a): anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	dust = CPUParticles3D.new()
	var quad := QuadMesh.new(); quad.size = Vector2(0.45, 0.45)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = dust_texture
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	dust.mesh = quad
	dust.emitting = false
	dust.amount = 18
	dust.lifetime = 0.6
	dust.local_coords = false            # puffs stay behind as the snail rolls away
	dust.position = Vector3(0, 0.08, -0.35)   # just behind and under the shell
	dust.direction = Vector3(0, 0.6, -1)
	dust.spread = 35.0
	dust.gravity = Vector3(0, 0.3, 0)
	dust.initial_velocity_min = 0.4
	dust.initial_velocity_max = 0.9
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.1
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)])
	dust.color_ramp = fade
	add_child(dust)
	anim.animation_started.connect(_on_anim)
	anim.animation_finished.connect(func(_n): dust.emitting = false)

func _on_anim(anim_name: StringName) -> void:
	# dust only during the rolling middle of ShellRoll
	dust.emitting = false
	if anim_name == "ShellRoll":
		var t := get_tree().create_timer(0.35)        # after the snail pulls into its shell
		t.timeout.connect(func(): if anim.current_animation == "ShellRoll": dust.emitting = true)
		var t2 := get_tree().create_timer(1.55)       # stop before it pops back out
		t2.timeout.connect(func(): dust.emitting = false)
