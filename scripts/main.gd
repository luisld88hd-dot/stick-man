extends Node2D

const FighterScript = preload("res://scripts/gameplay/fighter.gd")
const FLOOR_Y := 620.0

var p1
var p2
var bars: Array = []
var msg: Label
var btns := {}
var touches := {}
var prev := {}
var over := false
var over_t := 0.0


func _ready() -> void:
    RenderingServer.set_default_clear_color(Color(0.09, 0.1, 0.14))
    _build_arena()
    p1 = _spawn(0, Vector2(400, FLOOR_Y - 5), Color(0.31, 0.82, 1.0), false)
    p2 = _spawn(1, Vector2(880, FLOOR_Y - 5), Color(1.0, 0.45, 0.35), true)
    p1.enemy = p2
    p2.enemy = p1
    _build_hud()


func _spawn(i: int, pos: Vector2, col: Color, ai: bool):
    var f = FighterScript.new()
    f.idx = i
    f.color = col
    f.is_ai = ai
    f.position = pos
    f.died.connect(_on_died)
    add_child(f)
    return f


func _build_arena() -> void:
    var sb := StaticBody2D.new()
    sb.collision_layer = 1
    var pm := PhysicsMaterial.new()
    pm.friction = 1.0
    sb.physics_material_override = pm
    add_child(sb)
    for r in [Rect2(-100, FLOOR_Y, 1480, 100), Rect2(-40, -400, 80, 1400), Rect2(1240, -400, 80, 1400)]:
        var cs := CollisionShape2D.new()
        var s := RectangleShape2D.new()
        s.size = r.size
        cs.shape = s
        cs.position = r.position + r.size / 2.0
        sb.add_child(cs)
    queue_redraw()


func _draw() -> void:
    draw_rect(Rect2(0, FLOOR_Y, 1280, 100), Color(0.16, 0.18, 0.25))
    draw_line(Vector2(0, FLOOR_Y), Vector2(1280, FLOOR_Y), Color(0.4, 0.5, 0.7), 4.0)


func _build_hud() -> void:
    var cl := CanvasLayer.new()
    add_child(cl)
    for i in 2:
        var bar := ProgressBar.new()
        bar.max_value = 100
        bar.value = 100
        bar.show_percentage = false
        bar.size = Vector2(450, 26)
        bar.position = Vector2(30 if i == 0 else 800, 24)
        bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
        cl.add_child(bar)
        bars.append(bar)
    msg = Label.new()
    msg.position = Vector2(0, 250)
    msg.size = Vector2(1280, 100)
    msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    msg.add_theme_font_size_override("font_size", 56)
    msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    cl.add_child(msg)
    var defs := {
        "left": [Rect2(30, 540, 140, 140), "<"],
        "right": [Rect2(190, 540, 140, 140), ">"],
        "jump": [Rect2(1100, 380, 140, 140), "SALTO"],
        "punch": [Rect2(940, 540, 140, 140), "PUÑO"],
        "kick": [Rect2(1100, 540, 140, 140), "PATADA"],
    }
    for k in defs:
        var r := ColorRect.new()
        r.color = Color(1, 1, 1, 0.18)
        r.position = defs[k][0].position
        r.size = defs[k][0].size
        r.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var l := Label.new()
        l.text = defs[k][1]
        l.size = r.size
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        l.mouse_filter = Control.MOUSE_FILTER_IGNORE
        r.add_child(l)
        cl.add_child(r)
        btns[k] = r


func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            touches[event.index] = event.position
        else:
            touches.erase(event.index)
    elif event is InputEventScreenDrag:
        touches[event.index] = event.position
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            touches[-1] = event.position
        else:
            touches.erase(-1)
    elif event is InputEventMouseMotion and touches.has(-1):
        touches[-1] = event.position


func _held(name: String) -> bool:
    for pos in touches.values():
        if btns[name].get_global_rect().has_point(pos):
            return true
    return false


func _edge(name: String, now: bool) -> bool:
    var r: bool = now and not prev.get(name, false)
    prev[name] = now
    return r


func _on_died(f) -> void:
    over = true
    msg.text = "¡GANASTE!" if f == p2 else "PERDISTE"
    msg.text += "\nToca o presiona R para reiniciar"


func _physics_process(delta: float) -> void:
    bars[0].value = p1.hp
    bars[1].value = p2.hp
    if over:
        over_t += delta
        if over_t > 1.0 and (Input.is_key_pressed(KEY_R) or touches.size() > 0):
            get_tree().reload_current_scene()
        return
    var l := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or _held("left")
    var r := Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) or _held("right")
    p1.move_dir = float(r) - float(l)
    if _edge("jump", Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_SPACE) or _held("jump")):
        p1.jump()
    if _edge("punch", Input.is_key_pressed(KEY_J) or _held("punch")):
        p1.punch()
    if _edge("kick", Input.is_key_pressed(KEY_K) or _held("kick")):
        p1.kick()
