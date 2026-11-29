extends Node3D
## Attach to the node that holds the imported Flutte_soft_style_rigged.glb.
## Flute stands still in "Idle" and, at random moments (every 4-12 s),
## plays one fidget: look around, tail wag, stretch or a happy bounce.
## Call set_idle(false) when he starts moving/attacking, set_idle(true) when he stops.

const FIDGETS := ["Idle_LookAround", "Idle_TailWag", "Idle_Stretch", "Idle_Bounce"]
const LOOPING := ["Idle", "Walk", "Run", "Fall", "Swim", "Idle_Long"]
@export var min_wait := 4.0
@export var max_wait := 12.0
@export var blend := 0.25

@onready var anim: AnimationPlayer = find_child("AnimationPlayer", true, false)

var _is_idle := true
var _timer := 0.0
var _next := 0.0
var _last := ""

func _ready() -> void:
	randomize()
	for a in LOOPING:
		if anim.has_animation(a):
			anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	anim.animation_finished.connect(_on_animation_finished)
	set_idle(true)

func set_idle(value: bool) -> void:
	_is_idle = value
	if value:
		anim.play("Idle", blend)
		_schedule()

func _schedule() -> void:
	_timer = 0.0
	_next = randf_range(min_wait, max_wait)

func _process(delta: float) -> void:
	if not _is_idle or anim.current_animation != "Idle":
		return
	_timer += delta
	if _timer >= _next:
		var choices := FIDGETS.filter(func(f): return f != _last)
		_last = choices.pick_random()
		anim.play(_last, blend)

func _on_animation_finished(anim_name: StringName) -> void:
	if _is_idle and String(anim_name) in FIDGETS:
		anim.play("Idle", blend)
		_schedule()
