extends Node2D

signal died(f)

const MOVE_ACC := 2200.0
const MAX_SPEED := 340.0
const JUMP_V := 650.0

var idx := 0
var is_ai := false
var color := Color.WHITE
var hp := 100.0
var dead := false
var facing := 1
var move_dir := 0.0
var enemy
var torso: RigidBody2D
var head: RigidBody2D
var arm_l: RigidBody2D
var arm_r: RigidBody2D
var leg_l: RigidBody2D
var leg_r: RigidBody2D
var parts: Array = []
var lines: Array = []
var active_part: RigidBody2D
var active_t := 0.0
var hit_done := false
var cd := 0.0
var ai_t := 0.0
var flash := 0.0


func _ready() -> void:
    torso = _part(Vector2(0, -70), Vector2(12, 50), 5.0)
    head = _part(Vector2(0, -107), Vector2(24, 24), 1.0)
    arm_l = _part(Vector2(-3, -68), Vector2(8, 44), 1.2)
    arm_r = _part(Vector2(3, -68), Vector2(8, 44), 1.2)
    leg_l = _part(Vector2(-5, -22), Vector2(10, 44), 2.0, 0.6)
    leg_r = _part(Vector2(5, -22), Vector2(10, 44), 2.0, 0.6)
    _joint(torso, head, Vector2(0, -96))
    _joint(torso, arm_l, Vector2(-3, -90))
    _joint(torso, arm_r, Vector2(3, -90))
    _joint(torso, leg_l, Vector2(-5, -45))
    _joint(torso, leg_r, Vector2(5, -45))
    arm_r.body_entered.connect(_on_hit.bind(arm_r))
    leg_r.body_entered.connect(_on_hit.bind(leg_r))


func _part(pos: Vector2, size: Vector2, mass: float, friction := 0.3) -> RigidBody2D:
    var b := RigidBody2D.new()
    b.position = pos
    b.mass = mass
    b.collision_layer = 2 << idx
    b.collision_mask = 1 | (2 << (1 - idx))
    b.contact_monitor = true
    b.max_contacts_reported = 4
    b.linear_damp = 0.4
    b.angular_damp = 1.0
    var pm := PhysicsMaterial.new()
    pm.friction = friction
    b.physics_material_override = pm
    var cs := CollisionShape2D.new()
    var cap := CapsuleShape2D.new()
    cap.radius = size.x / 2.0
    cap.height = size.y
    cs.shape = cap
    b.add_child(cs)
    var half := maxf(size.y / 2.0 - size.x / 2.0, 0.1)
    var ln := Line2D.new()
    ln.points = PackedVector2Array([Vector2(0, -half), Vector2(0, half)])
    ln.width = size.x
    ln.default_color = color
    ln.begin_cap_mode = Line2D.LINE_CAP_ROUND
    ln.end_cap_mode = Line2D.LINE_CAP_ROUND
    b.add_child(ln)
    lines.append(ln)
    b.set_meta("fighter", self)
    add_child(b)
    parts.append(b)
    return b


func _joint(a: RigidBody2D, b: RigidBody2D, pos: Vector2) -> void:
    var j := PinJoint2D.new()
    j.position = pos
    add_child(j)
    j.node_a = j.get_path_to(a)
    j.node_b = j.get_path_to(b)


func _pd(b: RigidBody2D, target: float, k: float, d: float) -> void:
    var err := angle_difference(b.rotation, target)
    b.apply_torque(k * err - d * b.angular_velocity)


func _grounded() -> bool:
    var space := get_world_2d().direct_space_state
    for l in [leg_l, leg_r]:
        var q := PhysicsRayQueryParameters2D.create(l.global_position, l.global_position + Vector2(0, 30), 1)
        if not space.intersect_ray(q).is_empty():
            return true
    return false


func _physics_process(delta: float) -> void:
    if dead:
        return
    cd -= delta
    flash = maxf(0.0, flash - delta)
    var c := color.lerp(Color.WHITE, 1.0 if flash > 0.0 else 0.0)
    for l in lines:
        l.default_color = c
    if is_ai:
        _think(delta)
    if enemy != null and not enemy.dead:
        facing = 1 if enemy.torso.global_position.x > torso.global_position.x else -1
    if active_t > 0.0:
        active_t -= delta
        if active_t <= 0.0:
            active_part = null
    _pd(torso, 0.0, 120000.0, 15000.0)
    _pd(head, 0.0, 4000.0, 400.0)
    var guard := -facing * 0.35
    _pd(arm_l, guard, 20000.0, 2500.0)
    if active_part == arm_r:
        _pd(arm_r, -facing * 1.45, 60000.0, 2500.0)
    else:
        _pd(arm_r, guard, 20000.0, 2500.0)
    _pd(leg_l, 0.0, 30000.0, 4000.0)
    if active_part == leg_r:
        _pd(leg_r, -facing * 1.3, 70000.0, 4000.0)
    else:
        _pd(leg_r, 0.0, 30000.0, 4000.0)
    var vx := torso.linear_velocity.x
    if move_dir != 0.0 and (absf(vx) < MAX_SPEED or signf(vx) != signf(move_dir)):
        for p in parts:
            p.apply_central_force(Vector2(move_dir * MOVE_ACC * p.mass, 0))


func jump() -> void:
    if dead or not _grounded():
        return
    for p in parts:
        p.apply_central_impulse(Vector2(0, -JUMP_V * p.mass))


func punch() -> void:
    _start(arm_r, 0.22, Vector2(facing * 520.0, -60.0))


func kick() -> void:
    _start(leg_r, 0.28, Vector2(facing * 560.0, -120.0))


func _start(p: RigidBody2D, dur: float, imp: Vector2) -> void:
    if dead or cd > 0.0:
        return
    cd = 0.45
    active_part = p
    active_t = dur
    hit_done = false
    p.apply_central_impulse(imp * p.mass)
    torso.apply_central_impulse(Vector2(imp.x * 0.2 * torso.mass, 0))


func _on_hit(body: Node, part: RigidBody2D) -> void:
    if dead or part != active_part or active_t <= 0.0 or hit_done:
        return
    if not body.has_meta("fighter"):
        return
    var f = body.get_meta("fighter")
    if f == self or f.dead:
        return
    var spd: float = (part.linear_velocity - body.linear_velocity).length()
    if spd < 200.0:
        return
    hit_done = true
    f.take_hit(clampf(spd / 45.0, 5.0, 26.0), facing, spd)


func take_hit(dmg: float, dir: int, spd: float) -> void:
    if dead:
        return
    hp = maxf(0.0, hp - dmg)
    flash = 0.12
    var k := clampf(spd, 300.0, 900.0)
    for p in parts:
        p.apply_central_impulse(Vector2(dir * k * 0.6 * p.mass, -k * 0.25 * p.mass))
    if hp <= 0.0:
        dead = true
        died.emit(self)


func _think(delta: float) -> void:
    if enemy == null or enemy.dead:
        move_dir = 0.0
        return
    ai_t -= delta
    var dx: float = enemy.torso.global_position.x - torso.global_position.x
    move_dir = signf(dx) if absf(dx) > 60.0 else 0.0
    if ai_t <= 0.0:
        ai_t = randf_range(0.35, 0.9)
        if absf(dx) < 85.0:
            if randf() < 0.6:
                punch()
            else:
                kick()
        elif randf() < 0.12:
            jump()
