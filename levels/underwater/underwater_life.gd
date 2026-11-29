extends Node2D
## FLUTTE — underwater life: schools of fish swimming back and forth, and bubbles rising from the sea floor.
## Add this node as a CHILD of the Sprite2D showing underwater_bg.png (with "Centered" turned OFF),
## so its coordinates match the picture's pixels (2172 x 724).

@export var fish_texture: Texture2D = preload("res://flutte_assets/levels/underwater/fish.png")
@export var bubble_texture: Texture2D = preload("res://flutte_assets/levels/underwater/bubble.png")
@export var area := Rect2(120, 200, 1930, 330)      # where fish may swim (picture pixels)
@export var schools := 3
@export var fish_scale := 0.28
@export var bubble_spots := PackedVector2Array([Vector2(250, 600), Vector2(700, 560), Vector2(1380, 590), Vector2(1830, 560)])

class School:
	var fish: Array[Sprite2D] = []
	var offsets: Array[Vector2] = []
	var pos := Vector2.ZERO
	var dir := 1.0
	var speed := 60.0
	var phase := 0.0
	var wait := 0.0

var _schools: Array[School] = []

func _ready() -> void:
	randomize()
	for i in schools:
		var s := School.new()
		var count := randi_range(2, 4)
		for k in count:
			var f := Sprite2D.new()
			f.texture = fish_texture
			var sc := fish_scale * randf_range(0.85, 1.1)
			f.scale = Vector2(sc, sc)
			add_child(f)
			s.fish.append(f)
			s.offsets.append(Vector2(randf_range(-70, 70), randf_range(-35, 35)))
		_respawn(s, true)
		_schools.append(s)
	for p in bubble_spots:
		_add_bubbles(p)

func _respawn(s: School, anywhere := false) -> void:
	s.dir = 1.0 if randf() < 0.5 else -1.0
	s.speed = randf_range(45.0, 90.0)
	s.phase = randf() * TAU
	var y := randf_range(area.position.y, area.end.y)
	var x := randf_range(area.position.x, area.end.x) if anywhere else (area.position.x - 120.0 if s.dir > 0 else area.end.x + 120.0)
	s.pos = Vector2(x, y)
	s.wait = 0.0 if anywhere else randf_range(0.5, 5.0)
	for f in s.fish:
		f.flip_h = s.dir > 0          # the sprite faces left; flip when swimming right
		f.visible = s.wait <= 0.0

func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for s in _schools:
		if s.wait > 0.0:
			s.wait -= delta
			if s.wait <= 0.0:
				for f in s.fish: f.visible = true
			continue
		s.pos.x += s.dir * s.speed * delta
		for i in s.fish.size():
			var f := s.fish[i]
			var bob := sin(t * 2.2 + s.phase + i * 1.3) * 6.0
			var wiggle := sin(t * 9.0 + i) * 0.05
			f.position = s.pos + s.offsets[i] + Vector2(0, bob)
			f.rotation = wiggle
		if (s.dir > 0 and s.pos.x > area.end.x + 160.0) or (s.dir < 0 and s.pos.x < area.position.x - 160.0):
			_respawn(s)

func _add_bubbles(at: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.texture = bubble_texture
	p.position = at
	p.amount = 6
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.randomness = 0.8
	p.direction = Vector2(0, -1)
	p.spread = 8.0
	p.gravity = Vector2(0, -12)
	p.initial_velocity_min = 45.0
	p.initial_velocity_max = 75.0
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.3
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(20, 4)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.1, 0.85, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	p.color_ramp = fade
	add_child(p)
