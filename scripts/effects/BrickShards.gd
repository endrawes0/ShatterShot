extends Node2D
class_name BrickShards

# One canvas item and a bounded pool for all glass fragments in the room.
const CAPACITY: int = 384
const SHARD: PackedVector2Array = [Vector2(-4, 1), Vector2(1, -2), Vector2(5, 0), Vector2(-1, 2)]

class Fragment:
	var pos: Vector2
	var velocity: Vector2
	var angle: float
	var spin: float
	var color: Color
	var lifetime: float
	var age: float

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _pool: Array[Fragment] = []
var _active: int = 0

func _ready() -> void:
	z_index = 1
	set_process(false)

func burst(origin: Vector2, tint: Color, count: int) -> void:
	for i: int in mini(App.get_vfx_count(count), CAPACITY - _active):
		if _pool.size() == _active:
			_pool.append(Fragment.new())
		var shard: Fragment = _pool[_active]
		_active += 1
		shard.pos = origin + Vector2(_rng.randf_range(-10, 10), _rng.randf_range(-8, 8))
		shard.velocity = Vector2(_rng.randf_range(-120, 120), _rng.randf_range(-320, 120))
		shard.angle = shard.velocity.angle()
		shard.spin = shard.velocity.x * 0.045
		shard.color = tint
		shard.age = 0.0
		shard.lifetime = _rng.randf_range(1.2, 4.0) if _rng.randf() < 0.08 else _rng.randf_range(0.5, 2.0)
	set_process(_active > 0)

func _process(delta: float) -> void:
	var bottom: float = App.get_layout_size().y + 100.0
	for i: int in range(_active - 1, -1, -1):
		var shard: Fragment = _pool[i]
		shard.age += delta
		if shard.age >= shard.lifetime or shard.pos.y > bottom:
			_active -= 1
			_pool[i] = _pool[_active]
			_pool[_active] = shard
			continue
		shard.angle += shard.spin * delta
		shard.velocity.y += 700.0 * delta
		shard.velocity = shard.velocity.limit_length(320.0)
		shard.pos += shard.velocity * delta
		shard.color.a = 1.0 - shard.age / shard.lifetime
	queue_redraw()
	set_process(_active > 0)

func _draw() -> void:
	for i: int in _active:
		var shard: Fragment = _pool[i]
		draw_set_transform(shard.pos, shard.angle)
		draw_colored_polygon(SHARD, shard.color)
