extends Node2D

@export var level: int = 1
@onready var ground: TileMapLayer = $TileMapLayer
@onready var captain: IsoUnit = $TileMapLayer/Avatar2D
const KNIGHT = preload("res://unit_pack/blue_knight/blue_knight.tscn")
const ENEMY = preload("res://unit_pack/red_swordsman/red_swordsman.tscn")
const SIDES = [TileSet.CELL_NEIGHBOR_TOP_RIGHT_SIDE, TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_SIDE, TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_SIDE, TileSet.CELL_NEIGHBOR_TOP_LEFT_SIDE]
var cells: Array[Vector2i] = []
var zone: Array[Vector2i] = []
var allies: Array[IsoUnit] = []
var enemies: Array[IsoUnit] = []
var hp: Dictionary = {}
var moves: Dictionary = {}
var attacked: Dictionary = {}
var auto_button: Button
var health_labels: Dictionary = {}
var selected: IsoUnit
var placing := true
var busy := false
var finished := false
var defeated := false
var enemy_phase := false
var auto_phase := false
var status: Label
var action: Button
var turn := 1
var roles: Dictionary = {}
var retreat_count: Dictionary = {}
var blue_roster: Array = []
var red_roster: Array = []
var hazards: Array[Vector2i] = []
var enemy_zone: Array[Vector2i] = []
const STEPS_PER_TURN := 4
var max_hp := {"captain": 10, "knight": 8, "guard": 9, "swordsman": 5, "archer": 4}
var damage := {"captain": 4, "knight": 3, "guard": 2, "swordsman": 2, "archer": 2}
var names := {"captain":"Капитан", "knight":"Рыцарь", "guard":"Стражник", "swordsman":"Мечник", "archer":"Лучник"}
var variant: OptionButton
var roster_button: OptionButton
var overlay: Node2D

func configure(recruited: bool = false) -> void:
	blue_roster = ["captain"]
	red_roster = []
	var b = [[4,0,0,0],[4,0,0,0],[4,0,0,1],[4,1,0,0],[3,2,0,0],[2,1,0,0],[2,1,0,0]][level-1]
	var r = [[0,4,0,0],[0,7,0,0],[0,5,1,0],[0,8,0,2],[0,6,4,0],[1,0,5,0],[3,0,2,1]][level-1]
	if level == 4 and recruited:
		b = [4,2,2,0]
		r = [0,5,0,1]
	if level == 7:
		red_roster.append("captain")
	for i in range(4):
		var role: String = ["knight","swordsman","guard","archer"][i]
		for j in range(b[i]):
			blue_roster.append(role)
		for j in range(r[i]):
			red_roster.append(role)

func create_unit(role: String, blue: bool, c: Vector2i) -> IsoUnit:
	var u: IsoUnit
	if role == "captain" and blue:
		u = captain
	else:
		var skin := "red_knight" if role == "captain" else ("blue_" if blue else "red_") + role
		var scene: PackedScene = load("res://unit_pack/%s/%s.tscn" % [skin,skin])
		u = scene.instantiate()
		ground.add_child(u)
	u.show()
	u.z_index = 2
	u.place_on_cell(ground,c)
	roles[u] = role
	hp[u] = max_hp[role] + (4 if level == 3 and not blue and role == "guard" else 0)
	retreat_count[u] = 0
	if health_labels.has(u) and is_instance_valid(health_labels[u]):
		health_labels[u].queue_free()
	var bar := ProgressBar.new()
	bar.position = Vector2(-16,-72)
	bar.size = Vector2(32,6)
	bar.max_value = hp[u]
	bar.value = hp[u]
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	u.add_child(bar)
	health_labels[u] = bar
	return u


func _ready() -> void:
	configure()
	captain.hide()
	for c in ground.get_used_cells():
		var source := ground.get_cell_source_id(c)
		if level == 3 and source == 13:
			hazards.append(c)
			continue
		if level == 2 and source == 16 and (ground.get_cell_atlas_coords(c).y == 1 or ground.get_cell_atlas_coords(c) == Vector2i(0,2)):
			hazards.append(c)
			continue
		if source in [2,6,7,8,9,19,20]:
			continue
		if has_node("Decor") and $Decor.get_cell_source_id(c) != -1:
			continue
		cells.append(c)
	cells.sort_custom(func(a: Vector2i,b: Vector2i): return axis(a) < axis(b))
	if level == 3:
		for c in cells:
			if c.x <= 7:
				zone.append(c)
			elif c.x >= 12:
				enemy_zone.append(c)
	elif level == 4:
		for c in cells:
			if c.y >= 18:
				zone.append(c)
			elif c.y >= 4 and c.y <= 14:
				enemy_zone.append(c)
	else:
		for i in range(mini(cells.size(), maxi(20, int(cells.size()/3.0)))):
			zone.append(cells[i])
		for i in range(int(cells.size()*0.6),cells.size()):
			if cells[i] not in zone:
				enemy_zone.append(cells[i])
	if level == 3:
		var bridge_sprite: Sprite2D = ground.get_node("BeautifulBridge")
		bridge_sprite.position = (ground.map_to_local(Vector2i(9,9)) + ground.map_to_local(Vector2i(10,10))) / 2.0 - Vector2(0,10)
		for item in [[0, 0, "Tree-high.png"], [0, 1, "Tree.png"], [0, 3, "Flower-2.png"], [0, 4, "Tree-high.png"], [0, 7, "Flower-1.png"], [0, 8, "Flower-1.png"], [0, 12, "Tree-high.png"], [0, 14, "Flower-2.png"], [0, 15, "Bush.png"], [0, 16, "Tree-high.png"], [0, 17, "Tree.png"], [0, 18, "stone.png"], [1, 0, "Tree-high.png"], [1, 5, "stone.png"], [1, 6, "Flower-3.png"], [1, 8, "Flower-3.png"], [1, 15, "Flower-1.png"], [1, 16, "stone.png"], [1, 18, "Bush.png"], [2, 1, "Flower-1.png"], [2, 18, "Tree.png"], [3, 1, "stone.png"], [3, 18, "Flower-2.png"], [4, 1, "Flower-3.png"], [4, 17, "stone.png"], [4, 18, "stone.png"], [5, 17, "Flower-3.png"], [5, 18, "Flower-2.png"], [6, 18, "stone.png"], [7, 0, "Tree-high.png"], [7, 17, "Flower-3.png"], [7, 18, "stone.png"], [8, 0, "Tree.png"], [8, 17, "Flower-3.png"], [8, 18, "Tree-high.png"], [9, 1, "Flower-3.png"], [9, 18, "Flower-1.png"], [10, 0, "Bush.png"], [11, 0, "Flower-1.png"], [11, 1, "Flower-1.png"], [11, 18, "Flower-2.png"], [12, 1, "Flower-1.png"], [12, 18, "Flower-2.png"], [13, 0, "Flower-1.png"], [13, 17, "stone.png"], [14, 0, "Flower-2.png"], [14, 1, "Flower-3.png"], [14, 17, "Flower-3.png"], [14, 18, "Tree.png"], [15, 0, "Flower-1.png"], [15, 1, "stone.png"], [15, 17, "stone.png"], [15, 18, "Bush.png"], [16, 0, "Flower-2.png"], [16, 1, "stone.png"], [17, 0, "Flower-1.png"], [17, 4, "Flower-1.png"], [17, 6, "stone.png"], [17, 8, "stone.png"], [17, 11, "Flower-3.png"], [17, 13, "Flower-1.png"], [17, 16, "Flower-1.png"], [18, 0, "stone.png"], [18, 3, "Flower-2.png"], [18, 4, "Flower-2.png"], [18, 6, "Flower-2.png"], [18, 7, "Tree-high.png"], [18, 8, "Bush.png"], [18, 11, "Flower-1.png"], [18, 12, "Flower-1.png"], [18, 15, "Tree.png"], [18, 16, "Flower-2.png"], [18, 18, "Tree-high.png"]]:
			var sprite := Sprite2D.new()
			sprite.texture = load("res://" + item[2])
			ground.add_child(sprite)
			sprite.position = ground.map_to_local(Vector2i(item[0],item[1])) - Vector2(0, sprite.texture.get_height()/2.0 - 16)
			sprite.z_index = 1
	if not cells.is_empty():
		$Camera2D.global_position = ground.to_global(ground.map_to_local(cells[int(cells.size()/2.0)]))
	overlay = Node2D.new()
	overlay.z_index = 1
	add_child(overlay)
	overlay.draw.connect(draw_overlay)
	make_ui()
	refresh()

func axis(c: Vector2i) -> float:
	return ground.map_to_local(c).x

func spawn_red() -> bool:
	var pool: Array[Vector2i] = []
	for c in enemy_zone:
		if is_walkable(c) and occupant(c) == null and c not in zone:
			pool.append(c)
	if pool.size() < red_roster.size():
		return false
	pool.shuffle()
	for role in red_roster:
		enemies.append(create_unit(role,false,pool.pop_back()))
	return true

func make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	layer.add_child(panel)
	panel.position = Vector2(12,12)
	var column := VBoxContainer.new()
	panel.add_child(column)
	status = Label.new()
	column.add_child(status)
	if level == 4:
		variant = OptionButton.new()
		variant.add_item("Без переманивания")
		variant.add_item("Переманить стражников")
		column.add_child(variant)
		variant.item_selected.connect(change_variant)
	roster_button = OptionButton.new()
	column.add_child(roster_button)
	action = Button.new()
	column.add_child(action)
	action.pressed.connect(on_action)
	auto_button = Button.new()
	auto_button.text = "Автоход союзников"
	column.add_child(auto_button)
	auto_button.pressed.connect(on_auto_action)
	var reset := Button.new()
	reset.text = "Заново"
	column.add_child(reset)
	reset.pressed.connect(func(): get_tree().reload_current_scene())

func refresh() -> void:
	if finished:
		return
	auto_button.visible = not placing
	auto_button.disabled = busy
	if placing:
		var remaining := blue_roster.duplicate()
		for u in allies:
			remaining.erase(roles[u])
		var previous := roster_button.get_item_text(roster_button.selected) if roster_button.selected >= 0 else ""
		roster_button.clear()
		for role in names:
			if role in remaining:
				roster_button.add_item(names[role])
				roster_button.set_item_metadata(roster_button.item_count-1,role)
				if names[role] == previous:
					roster_button.select(roster_button.item_count-1)
		if roster_button.selected < 0 and roster_button.item_count > 0:
			roster_button.select(0)
		status.text = "Арена %d | Расстановка %d/%d\nЛКМ: поставить. ПКМ: убрать последнего." % [level,allies.size(),blue_roster.size()]
		action.text = "Начать бой"
		action.disabled = not remaining.is_empty()
	else:
		status.text = "Арена %d | Ход %d | Синие %d | Красные %d\nЛКМ: союзник → клетка или враг. ПКМ: отмена.\nЗавершить ход: только красные. Автоход: по желанию.\nГолубой: шаги. Оранжевый: дальность лучника.\n%s" % [level,turn,allies.size(),enemies.size(), "Выбери союзника" if not is_instance_valid(selected) else "%s | Шаги: %d | Атака: %s | HP: %d" % [names[roles[selected]],moves.get(selected,0),"нет" if attacked.get(selected,false) else "да",hp.get(selected,0)]]
		action.text = "Завершить ход"
		action.disabled = busy
	if is_instance_valid(overlay):
		overlay.queue_redraw()

func occupant(c: Vector2i) -> IsoUnit:
	for u in allies + enemies:
		if u.grid_pos == c:
			return u
	return null

func is_walkable(c: Vector2i) -> bool:
	if c not in cells or c in hazards:
		return false
	if has_node("Decor") and $Decor.get_cell_source_id(c) != -1:
		return false
	return ground.get_cell_source_id(c) != -1

func neighbors(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for side in SIDES:
		var n := ground.get_neighbor_cell(c,side)
		if is_walkable(n):
			out.append(n)
	return out

func route(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var q: Array[Vector2i] = [start]
	var prev: Dictionary = {}
	prev[start] = start
	var cursor := 0
	while cursor < q.size():
		var c := q[cursor]
		cursor += 1
		if c == goal:
			var path: Array[Vector2i] = [c]
			while c != start:
				c = prev[c]
				path.push_front(c)
			return path
		for n in neighbors(c):
			if not prev.has(n) and occupant(n) == null:
				prev[n] = c
				q.append(n)
	return []

func _unhandled_input(event: InputEvent) -> void:
	if busy or finished or not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if placing and not allies.is_empty():
			var u: IsoUnit = allies.pop_back()
			hp.erase(u)
			if u == captain:
				u.hide()
			else:
				u.queue_free()
		else:
			selected = null
		refresh()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	var c := ground.local_to_map(ground.get_local_mouse_position())
	if placing:
		if not is_walkable(c) or c not in zone or occupant(c) != null or allies.size() >= blue_roster.size():
			return
		if roster_button.selected < 0:
			return
		var role: String = roster_button.get_item_metadata(roster_button.selected)
		var u := create_unit(role,true,c)
		allies.append(u)
		refresh()
		return
	var target := occupant(c)
	if target in allies:
		selected = target
	elif is_instance_valid(selected):
		var u := selected
		busy = true
		refresh()
		if target in enemies:
			await engage(u,target)
		elif target == null and c in cells:
			var path := route(u.grid_pos,c)
			await spend_move(u,path)
		busy = false
	refresh()

func hit(attacker: IsoUnit, target: IsoUnit) -> void:
	if finished or not hp.has(attacker) or not hp.has(target) or (enemy_phase and attacker in allies) or attacked.get(attacker,false) or distance(attacker.grid_pos,target.grid_pos) > attack_range(attacker):
		return
	attacked[attacker] = true
	busy = true
	refresh()
	attacker.direction = attacker.get_direction(target.global_position-attacker.global_position)
	for prefix in ["attack_swing_", "swing_", "attack_lunge_"]:
		var a: String = prefix + attacker.direction
		if attacker.anim.sprite_frames.has_animation(a):
			attacker.anim.play(a)
			break
	await get_tree().create_timer(0.45).timeout
	attacker.show_idle()
	hp[target] -= damage[roles[attacker]]
	health_labels[target].value = hp[target]
	if hp[target] <= 0:
		allies.erase(target)
		enemies.erase(target)
		hp.erase(target)
		moves.erase(target)
		if selected == target:
			selected = null
		target.queue_free()
	check_end()

func check_end() -> void:
	if not hp.has(captain) or enemies.is_empty():
		defeated = not hp.has(captain)
		finished = true
		auto_button.disabled = true
		status.text = "GAME OVER — капитан погиб" if defeated else "Победа!"
		action.text = "Следующая арена" if not defeated and enemies.is_empty() and level < 7 else "Начать заново"
		action.disabled = false

func on_action() -> void:
	if finished:
		if not defeated and enemies.is_empty() and level < 7:
			get_tree().change_scene_to_file("res://World%d.tscn" % (level+1))
		else:
			get_tree().reload_current_scene()
		return
	if busy:
		return
	if placing:
		if allies.size() != blue_roster.size():
			return
		if not spawn_red():
			status.text = "Недостаточно свободных клеток для красных"
			return
		placing = false
		roster_button.hide()
		if is_instance_valid(variant):
			variant.hide()
	else:
		busy = true
		selected = null
		refresh()
		enemy_phase = true
		for a in allies:
			moves[a] = 0
			attacked[a] = true
		for team in [enemies]:
			for e in team.duplicate():
				if finished:
					break
				if not is_instance_valid(e) or not hp.has(e):
					continue
				await ai_turn(e, enemies, allies)
				busy = true
		enemy_phase = false
		busy = false
		if finished:
			return
		turn += 1
	for a in allies + enemies:
		moves[a] = 6 if roles[a] == "swordsman" else STEPS_PER_TURN
		attacked[a] = false
	refresh()

func on_auto_action() -> void:
	if busy or finished or placing:
		return
	busy = true
	selected = null
	refresh()
	auto_phase = true
	for u in allies.duplicate():
		if finished:
			break
		if is_instance_valid(u) and hp.has(u) and not attacked.get(u,false):
			await ai_turn(u,allies,enemies)
			busy = true
	auto_phase = false
	busy = false
	refresh()

func change_variant(index: int) -> void:
	for u in allies.duplicate():
		if u == captain:
			u.hide()
		else:
			u.queue_free()
	allies.clear()
	hp.clear()
	roles.clear()
	configure(index == 1)
	refresh()

func remove_unit(u: IsoUnit) -> void:
	allies.erase(u)
	enemies.erase(u)
	hp.erase(u)
	moves.erase(u)
	roles.erase(u)
	if selected == u:
		selected = null
	u.queue_free()

func distance(a: Vector2i,b: Vector2i) -> int:
	var delta := ground.map_to_local(a)-ground.map_to_local(b)
	return roundi(maxf(absf(delta.x)/32.0,absf(delta.y)/16.0))

func attack_range(u: IsoUnit) -> int:
	return 4 if roles[u] == "archer" else 1

func closest(u: IsoUnit, group: Array) -> IsoUnit:
	var best: IsoUnit = null
	for v in group:
		if v != u and (best == null or distance(u.grid_pos,v.grid_pos) < distance(u.grid_pos,best.grid_pos)):
			best = v
	return best

func of_role(group: Array, role: String) -> Array:
	return group.filter(func(v): return roles[v] == role)

func spend_move(u: IsoUnit, path: Array[Vector2i]) -> void:
	if finished or (enemy_phase and u in allies):
		return
	var steps := mini(int(moves.get(u,0)),path.size()-1)
	if steps <= 0:
		return
	var short_path: Array[Vector2i] = []
	for i in range(steps+1):
		if not is_walkable(path[i]) or (i > 0 and occupant(path[i]) != null):
			return
		short_path.append(path[i])
	moves[u] -= steps
	await u.follow_path(short_path)
	

func move_near(u: IsoUnit, target: IsoUnit, limit: int = STEPS_PER_TURN, reach: int = 1) -> void:
	var best: Array[Vector2i] = []
	for c in cells:
		if distance(c,target.grid_pos) > reach or occupant(c) != null:
			continue
		var p := route(u.grid_pos,c)
		if p.size() > 1 and (best.is_empty() or p.size() < best.size()):
			best = p
	if not best.is_empty():
		best.resize(mini(best.size(),limit+1))
		await spend_move(u,best)

func engage(u: IsoUnit,target: IsoUnit) -> void:
	if attacked.get(u,false):
		return
	if distance(u.grid_pos,target.grid_pos) > attack_range(u):
		await move_near(u,target,int(moves.get(u,0)),attack_range(u))
	if hp.has(u) and hp.has(target) and distance(u.grid_pos,target.grid_pos) <= attack_range(u):
		await hit(u,target)

func ai_turn(u: IsoUnit, friends: Array, foes: Array) -> void:
	if finished or (u in allies and not auto_phase) or foes.is_empty() or attacked.get(u,false):
		return
	var role: String = roles[u]
	var target: IsoUnit = closest(u,foes)
	var captains: Array = of_role(foes,"captain")
	var guards: Array = of_role(friends,"guard")
	if role == "captain":
		if hp[u] * 2 < max_hp[role] and not guards.is_empty():
			var guard: IsoUnit = closest(u,guards)
			if distance(u.grid_pos,guard.grid_pos) > 1:
				await move_near(u,guard)
			return
		if not captains.is_empty():
			target = captains[0]
		var escort: IsoUnit = closest(u,of_role(friends,"knight") + of_role(friends,"swordsman"))
		if escort != null and distance(u.grid_pos,escort.grid_pos) > 2:
			await move_near(u,escort)
	elif role == "knight":
		var best := -1
		for v in foes:
			if roles[v] == "captain" and distance(u.grid_pos,v.grid_pos) <= 2:
				target = v
				break
			if roles[v] != "captain":
				var score: int = damage[roles[v]] + max_hp[roles[v]]
				if score > best:
					best = score
					target = v
	elif role == "swordsman" or role == "archer":
		var best := 9999
		for v in foes:
			var score: int = hp[v] if role == "archer" else hp[v] + damage[roles[v]] - (100 if roles[v] == "archer" else 0)
			if score < best:
				best = score
				target = v
		if role == "archer" and u in enemies:
			var near: IsoUnit = closest(u,foes)
			if distance(u.grid_pos,near.grid_pos) <= 1:
				if moves.get(u,0) >= 2 and not attacked.get(u,false) and retreat_count[u] < 4 and randf() < 0.25:
					var path: Array[Vector2i] = [u.grid_pos]
					for i in range(2):
						var next: Vector2i = path.back()
						for c in neighbors(next):
							if c not in hazards and occupant(c) == null and distance(c,near.grid_pos) > distance(next,near.grid_pos):
								next = c
						if next == path.back():
							break
						path.append(next)
					if path.size() > 1:
						retreat_count[u] += 1
						await spend_move(u,path)
						return
				retreat_count[u] = 0
				target = near
	elif role == "guard":
		var archers: Array = of_role(friends,"archer")
		var index := guards.find(u)
		if index >= 0 and index < archers.size() and distance(u.grid_pos,archers[index].grid_pos) > 1:
			await move_near(u,archers[index])
	# Reevaluate the knight priority after every movement step.
	if role == "knight":
		while not finished and moves.get(u,0) > 0:
			for v in captains:
				if distance(u.grid_pos,v.grid_pos) <= 2:
					target = v
					break
			if distance(u.grid_pos,target.grid_pos) <= attack_range(u):
				break
			var before: Vector2i = u.grid_pos
			await move_near(u,target,1,attack_range(u))
			if before == u.grid_pos:
				break
		for v in captains:
			if distance(u.grid_pos,v.grid_pos) <= 2:
				target = v
				break
		if distance(u.grid_pos,target.grid_pos) <= attack_range(u):
			await hit(u,target)
	else:
		await engage(u,target)
	if not finished and not attacked.get(u,false):
		for v in foes.duplicate():
			if hp.has(v) and distance(u.grid_pos,v.grid_pos) <= attack_range(u):
				await hit(u,v)
				break
	if not finished and not attacked.get(u,false) and moves.get(u,0) > 0:
		var alternatives := foes.duplicate()
		alternatives.sort_custom(func(a,b): return distance(u.grid_pos,a.grid_pos) < distance(u.grid_pos,b.grid_pos))
		for v in alternatives:
			if not hp.has(v):
				continue
			var before: Vector2i = u.grid_pos
			await engage(u,v)
			if finished or attacked.get(u,false) or before != u.grid_pos:
				break

func draw_overlay() -> void:
	if finished or not is_instance_valid(ground):
		return
	if placing:
		for c in zone:
			paint(c,Color(0.2,0.5,1.0,0.35))
	elif is_instance_valid(selected):
		for c in cells:
			if occupant(c) == null and distance(selected.grid_pos,c) <= int(moves.get(selected,0)):
				var path := route(selected.grid_pos,c)
				if path.size() > 1 and path.size()-1 <= int(moves.get(selected,0)):
					paint(c,Color(0.2,0.7,1.0,0.3))
		if roles[selected] == "archer" and not attacked.get(selected,false):
			for c in cells:
				if c != selected.grid_pos and distance(selected.grid_pos,c) <= attack_range(selected):
					paint(c,Color(1.0,0.45,0.1,0.25))
		paint(selected.grid_pos,Color(1,0.8,0,0.55))

func paint(c: Vector2i, color: Color) -> void:
	var p := to_local(ground.to_global(ground.map_to_local(c)))
	overlay.draw_colored_polygon(PackedVector2Array([p+Vector2(0,-16),p+Vector2(32,0),p+Vector2(0,16),p+Vector2(-32,0)]),color)
