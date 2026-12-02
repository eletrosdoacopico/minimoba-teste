extends Node2D

class Unit:
    extends RefCounted
    var kind := ""
    var team := 0
    var pos := Vector2.ZERO
    var hp := 1.0
    var max_hp := 1.0
    var speed := 0.0
    var dmg := 0.0
    var rng := 0.0
    var atk_rate := 1.0
    var cd := 0.0
    var radius := 10.0
    var path: Array = []
    var wp_i := 1
    var alive := true
    var respawn := 0.0
    var retreating := false
    var skill_cd := [0.0, 0.0]

const MAP := Vector2(2400, 1400)
const BLUE := 0
const RED := 1
const BLUE_BASE := Vector2(200, 1200)
const RED_BASE := Vector2(2200, 200)
const MAX_CD := [5.0, 9.0]
const LANES := [
    [Vector2(200, 1200), Vector2(200, 200), Vector2(2200, 200)],
    [Vector2(200, 1200), Vector2(2200, 200)],
    [Vector2(200, 1200), Vector2(2200, 1200), Vector2(2200, 200)],
]
const TOWERS := [
    [BLUE, Vector2(200, 700)], [BLUE, Vector2(800, 900)], [BLUE, Vector2(900, 1200)],
    [RED, Vector2(1500, 200)], [RED, Vector2(1600, 500)], [RED, Vector2(2200, 700)],
]

var units: Array = []
var hero
var enemy
var blue_base
var red_base
var fx: Array = []
var rings: Array = []
var wave_t := 2.0
var game_over := false
var winner := -1
var over_t := 0.0
var time_alive := 0.0
var kills := [0, 0]
var cam := Camera2D.new()
var ui := Control.new()
var joy_id := -1
var joy_vec := Vector2.ZERO
var joy_origin := Vector2.ZERO


func _ready():
    randomize()
    var layer := CanvasLayer.new()
    add_child(layer)
    ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui.draw.connect(draw_ui)
    layer.add_child(ui)
    ui.set_anchors_preset(Control.PRESET_FULL_RECT)
    cam.position_smoothing_enabled = true
    cam.limit_left = 0
    cam.limit_top = 0
    cam.limit_right = int(MAP.x)
    cam.limit_bottom = int(MAP.y)
    add_child(cam)
    blue_base = make_unit("base", BLUE, BLUE_BASE)
    red_base = make_unit("base", RED, RED_BASE)
    for t in TOWERS:
        make_unit("tower", t[0], t[1])
    hero = make_unit("hero", BLUE, BLUE_BASE + Vector2(80, -80))
    enemy = make_unit("hero", RED, RED_BASE + Vector2(-80, 80))
    var p: Array = LANES[1].duplicate()
    p.reverse()
    enemy.path = p
    enemy.wp_i = 1
    cam.position = hero.pos
    cam.make_current()


func make_unit(kind, team, pos):
    var u := Unit.new()
    u.kind = kind
    u.team = team
    u.pos = pos
    match kind:
        "hero":
            u.hp = 700.0
            u.speed = 260.0
            u.dmg = 35.0
            u.rng = 170.0
            u.atk_rate = 0.7
            u.radius = 22.0
        "minion":
            u.hp = 150.0
            u.speed = 90.0
            u.dmg = 12.0
            u.rng = 60.0
            u.atk_rate = 1.0
            u.radius = 12.0
        "tower":
            u.hp = 900.0
            u.dmg = 45.0
            u.rng = 260.0
            u.atk_rate = 1.2
            u.radius = 28.0
        "base":
            u.hp = 2500.0
            u.radius = 44.0
    u.max_hp = u.hp
    units.append(u)
    return u


func team_color(t):
    return Color(0.3, 0.6, 1.0) if t == BLUE else Color(1.0, 0.35, 0.35)


func home(t):
    return BLUE_BASE if t == BLUE else RED_BASE


func spawn_wave():
    for lane in LANES:
        for i in 3:
            for team in [BLUE, RED]:
                var u = make_unit("minion", team, Vector2.ZERO)
                var p: Array = lane.duplicate()
                if team == RED:
                    p.reverse()
                var dir: Vector2 = (p[1] - p[0]).normalized()
                u.path = p
                u.wp_i = 1
                u.pos = p[0] - dir * i * 30.0 + Vector2(randf_range(-12, 12), randf_range(-12, 12))


func _process(delta):
    if game_over:
        over_t += delta
    else:
        time_alive += delta
        step(delta)
    cam.position = hero.pos
    queue_redraw()
    ui.queue_redraw()


func step(dt):
    wave_t -= dt
    if wave_t <= 0.0:
        wave_t = 22.0
        spawn_wave()
    for e in fx:
        e[2] -= dt
    fx = fx.filter(func(e): return e[2] > 0.0)
    for r in rings:
        r[2] -= dt
    rings = rings.filter(func(r): return r[2] > 0.0)
    for u in units.duplicate():
        if not u.alive and u.kind != "hero":
            continue
        u.cd = max(0.0, u.cd - dt)
        u.skill_cd[0] = max(0.0, u.skill_cd[0] - dt)
        u.skill_cd[1] = max(0.0, u.skill_cd[1] - dt)
        match u.kind:
            "hero":
                if u == hero:
                    update_player(u, dt)
                else:
                    update_bot(u, dt)
            "minion":
                update_minion(u, dt)
            "tower":
                update_tower(u, dt)
    units = units.filter(func(u): return u.alive or u.kind == "hero")


func find_target(u, r):
    var best = null
    var bs := 1e9
    for t in units:
        if not t.alive or t.team == u.team:
            continue
        var d: float = u.pos.distance_to(t.pos) - t.radius
        if d > r:
            continue
        var score := d
        if u.kind == "tower" and t.kind == "minion":
            score -= 1000.0
        if score < bs:
            bs = score
            best = t
    return best


func attack(u, t):
    if u.cd <= 0.0:
        u.cd = u.atk_rate
        hit(u, t, u.dmg)


func hit(a, t, dmg):
    t.hp -= dmg
    fx.append([a.pos, t.pos, 0.1, team_color(a.team)])
    if t.hp <= 0.0 and t.alive:
        t.alive = false
        if t.kind == "hero":
            t.respawn = 8.0
            kills[a.team] += 1
        elif t.kind == "base":
            game_over = true
            winner = a.team


func cast_skill(u, i):
    if not u.alive or u.skill_cd[i] > 0.0:
        return
    if i == 0:
        u.skill_cd[0] = MAX_CD[0]
        rings.append([u.pos, 170.0, 0.35, 0.35, team_color(u.team)])
        for t in units.duplicate():
            if t.alive and t.team != u.team and u.pos.distance_to(t.pos) - t.radius <= 170.0:
                hit(u, t, 70.0)
    else:
        u.skill_cd[1] = MAX_CD[1]
        u.hp = min(u.max_hp, u.hp + 180.0)
        rings.append([u.pos, 60.0, 0.5, 0.5, Color(0.4, 1.0, 0.5)])


func move_to(u, p, dt):
    var d: Vector2 = p - u.pos
    if d.length() > 4.0:
        u.pos += d.normalized() * min(u.speed * dt, d.length())


func base_regen(u, dt):
    if u.pos.distance_to(home(u.team)) < 220.0:
        u.hp = min(u.max_hp, u.hp + 60.0 * dt)


func respawn_hero(u):
    u.alive = true
    u.hp = u.max_hp
    u.retreating = false
    u.cd = 0.0
    if u.team == BLUE:
        u.pos = BLUE_BASE + Vector2(80, -80)
    else:
        u.pos = RED_BASE + Vector2(-80, 80)
        u.wp_i = 1


func update_player(u, dt):
    if not u.alive:
        u.respawn -= dt
        if u.respawn <= 0.0:
            respawn_hero(u)
        return
    var v := joy_vec
    var k := Vector2(
        int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A)),
        int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W)))
    if k != Vector2.ZERO:
        v = k.normalized()
    u.pos += v * u.speed * dt
    u.pos = u.pos.clamp(Vector2(20, 20), MAP - Vector2(20, 20))
    base_regen(u, dt)
    var t = find_target(u, u.rng)
    if t:
        attack(u, t)


func update_bot(u, dt):
    if not u.alive:
        u.respawn -= dt
        if u.respawn <= 0.0:
            respawn_hero(u)
        return
    base_regen(u, dt)
    if u.hp < u.max_hp * 0.3:
        u.retreating = true
    if u.hp >= u.max_hp * 0.9:
        u.retreating = false
    if u.retreating:
        cast_skill(u, 1)
        move_to(u, RED_BASE, dt)
        return
    var t = find_target(u, u.rng)
    if t:
        attack(u, t)
        if u.skill_cd[0] <= 0.0 and count_enemies_near(u, 170.0) >= 2:
            cast_skill(u, 0)
        return
    var t2 = find_target(u, u.rng + 200.0)
    if t2:
        move_to(u, t2.pos, dt)
        return
    if u.pos.distance_to(u.path[u.wp_i]) < 40.0 and u.wp_i < u.path.size() - 1:
        u.wp_i += 1
    move_to(u, u.path[u.wp_i], dt)


func count_enemies_near(u, r):
    var n := 0
    for t in units:
        if t.alive and t.team != u.team and u.pos.distance_to(t.pos) - t.radius <= r:
            n += 1
    return n


func update_minion(u, dt):
    var t = find_target(u, u.rng)
    if t:
        attack(u, t)
        return
    var wp: Vector2 = u.path[u.wp_i]
    if u.pos.distance_to(wp) < 20.0 and u.wp_i < u.path.size() - 1:
        u.wp_i += 1
        wp = u.path[u.wp_i]
    move_to(u, wp, dt)


func update_tower(u, dt):
    if u.cd <= 0.0:
        var t = find_target(u, u.rng)
        if t:
            attack(u, t)


func btn_pos(i, vs):
    return Vector2(vs.x - 130, vs.y - 110) if i == 0 else Vector2(vs.x - 270, vs.y - 90)


func btn_r(i):
    return 58.0 if i == 0 else 48.0


func _input(event):
    if game_over and over_t > 1.0:
        if (event is InputEventScreenTouch and event.pressed) or (event is InputEventKey and event.pressed):
            get_tree().reload_current_scene()
            return
    var vs := get_viewport().get_visible_rect().size
    if event is InputEventScreenTouch:
        if event.pressed:
            var hit_btn := false
            for i in 2:
                if event.position.distance_to(btn_pos(i, vs)) <= btn_r(i) + 10.0:
                    cast_skill(hero, i)
                    hit_btn = true
            if not hit_btn and event.position.x < vs.x * 0.5 and joy_id == -1:
                joy_id = event.index
                joy_origin = event.position
                joy_vec = Vector2.ZERO
        elif event.index == joy_id:
            joy_id = -1
            joy_vec = Vector2.ZERO
    elif event is InputEventScreenDrag:
        if event.index == joy_id:
            joy_vec = ((event.position - joy_origin) / 90.0).limit_length(1.0)
    elif event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_Q:
            cast_skill(hero, 0)
        elif event.keycode == KEY_E:
            cast_skill(hero, 1)


func _draw():
    draw_rect(Rect2(Vector2.ZERO, MAP), Color(0.16, 0.28, 0.18))
    var road := Color(0.36, 0.31, 0.22)
    for lane in LANES:
        draw_polyline(PackedVector2Array(lane), road, 100.0)
        for p in lane:
            draw_circle(p, 50.0, road)
    draw_rect(Rect2(Vector2.ZERO, MAP), Color(1, 1, 1, 0.3), false, 6.0)
    for kind in ["base", "tower", "minion", "hero"]:
        for u in units:
            if u.alive and u.kind == kind:
                draw_unit(u)
    for e in fx:
        draw_line(e[0], e[1], e[3], 3.0)
    for r in rings:
        var f: float = r[2] / r[3]
        draw_arc(r[0], r[1] * (1.0 - f), 0.0, TAU, 40, Color(r[4], f), 5.0)


func draw_unit(u):
    var c: Color = team_color(u.team)
    match u.kind:
        "base":
            draw_circle(u.pos, u.radius, c.darkened(0.3))
            draw_circle(u.pos, u.radius * 0.6, c)
        "tower":
            var s := Vector2(u.radius, u.radius) * 1.6
            draw_rect(Rect2(u.pos - s * 0.5, s), c.darkened(0.2))
            draw_arc(u.pos, u.rng, 0.0, TAU, 48, Color(c, 0.15), 2.0)
        "minion":
            draw_circle(u.pos, u.radius, c)
        "hero":
            draw_circle(u.pos, u.radius, c)
            draw_arc(u.pos, u.radius + 4.0, 0.0, TAU, 24, Color.WHITE, 3.0 if u == hero else 1.0)
    var w: float = max(u.radius * 2.0, 30.0)
    var y: float = u.pos.y - u.radius - 12.0
    draw_rect(Rect2(u.pos.x - w / 2.0, y, w, 5.0), Color(0, 0, 0, 0.6))
    var good := Color(0.3, 0.9, 0.4) if u.team == hero.team else Color(0.95, 0.35, 0.3)
    draw_rect(Rect2(u.pos.x - w / 2.0, y, w * clamp(u.hp / u.max_hp, 0.0, 1.0), 5.0), good)


func draw_ui():
    var vs := get_viewport().get_visible_rect().size
    var font := ThemeDB.fallback_font
    var jb := joy_origin if joy_id != -1 else Vector2(170, vs.y - 170)
    ui.draw_circle(jb, 90.0, Color(1, 1, 1, 0.08))
    ui.draw_arc(jb, 90.0, 0.0, TAU, 40, Color(1, 1, 1, 0.35), 3.0)
    ui.draw_circle(jb + joy_vec * 60.0, 36.0, Color(1, 1, 1, 0.3))
    var names := ["Nova", "Cura"]
    for i in 2:
        var p: Vector2 = btn_pos(i, vs)
        var r: float = btn_r(i)
        var is_ready: bool = hero.skill_cd[i] <= 0.0
        ui.draw_circle(p, r, Color(0.2, 0.5, 1.0, 0.45) if is_ready else Color(0, 0, 0, 0.45))
        ui.draw_arc(p, r, 0.0, TAU, 40, Color.WHITE, 3.0)
        if not is_ready:
            var frac: float = hero.skill_cd[i] / MAX_CD[i]
            ui.draw_arc(p, r - 6.0, -PI / 2.0, -PI / 2.0 + TAU * frac, 40, Color(1, 1, 1, 0.8), 5.0)
        ui.draw_string(font, p + Vector2(-r, 6.0), names[i], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 18)
    ui.draw_string(font, Vector2(0, 34), "Azul %d  x  %d Vermelho" % [kills[0], kills[1]], HORIZONTAL_ALIGNMENT_CENTER, vs.x, 22)
    draw_hud_bar(Vector2(20, 20), blue_base, Color(0.3, 0.6, 1.0), "Sua base")
    draw_hud_bar(Vector2(vs.x - 220, 20), red_base, Color(1.0, 0.35, 0.35), "Base inimiga")
    if not hero.alive and not game_over:
        ui.draw_string(font, Vector2(0, vs.y * 0.4), "Renascendo em %d s" % int(ceil(hero.respawn)), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 28)
    if time_alive < 10.0 and not game_over:
        ui.draw_string(font, Vector2(0, vs.y - 30), "Arraste à esquerda para mover. Ataque é automático. (PC: WASD, Q e E)", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 16, Color(1, 1, 1, 0.8))
    if game_over:
        ui.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.55))
        var txt := "VITÓRIA!" if winner == BLUE else "DERROTA"
        ui.draw_string(font, Vector2(0, vs.y * 0.45), txt, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 56)
        if over_t > 1.0:
            ui.draw_string(font, Vector2(0, vs.y * 0.45 + 50), "Toque para jogar de novo", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 22)


func draw_hud_bar(p, b, c, label):
    var font := ThemeDB.fallback_font
    ui.draw_string(font, p + Vector2(0, -2), label, HORIZONTAL_ALIGNMENT_LEFT, 200, 14)
    ui.draw_rect(Rect2(p + Vector2(0, 4), Vector2(200, 10)), Color(0, 0, 0, 0.5))
    ui.draw_rect(Rect2(p + Vector2(0, 4), Vector2(200.0 * clamp(b.hp / b.max_hp, 0.0, 1.0), 10)), c)
