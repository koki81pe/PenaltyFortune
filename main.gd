# ========================================
# PENALTY FORTUNE - MAIN GAME
# Juego de Penales por Turnos
# Versión: 3.09 - Arco agrandado y centrado correctamente
# ========================================
extends Node2D

# Estados del juego
enum State { MENU, SHOOTER_TURN, KEEPER_TURN, ANIMATING, ROUND_RESULT, GAME_END }
var current_state = State.MENU

# Detección de plataforma
var is_mobile = false
var is_web = false

# Configuración
var game_mode = "PVP"
var max_penalties = 5
var is_sudden_death = false

# Puntuación
var p1_score = 0
var p2_score = 0
var current_round = 1
var p1_is_shooting = true

# Selecciones
var shooter_choice = -1
var keeper_choice = -1

# Nodos UI
var menu_container
var game_container
var info_label
var score_label
var turn_indicator_label
var result_overlay

# Nodos de juego
var goal_frame  # Ahora será Sprite2D con sprite de arco
var goal_zones = []
var goal_click_areas = []
var goal_highlights = []
var highlight_timers = []  # Timers para ocultar highlights automáticamente
var player_sprite
var keeper_sprite
var ball_sprite  # Sprite2D que cambia entre ground y air
var ball_texture_ground  # Textura con sombra
var ball_texture_air     # Textura sin sombra
var player_label
var keeper_label

# Colores
var COLOR_GRASS = Color(0.2, 0.7, 0.3)
var COLOR_GOAL = Color(0.9, 0.9, 0.9)
var COLOR_NET = Color(0.7, 0.7, 0.7)
var COLOR_P1 = Color(0.2, 0.4, 0.9)
var COLOR_P2 = Color(0.9, 0.5, 0.2)

# Constantes
const GAME_WIDTH = 1280
const GAME_HEIGHT = 720
const GOAL_WIDTH = 700
const GOAL_HEIGHT = 350

func _ready():
	print("=== PENALTY FORTUNE v3.09 INICIANDO ===")
	
	# Detectar plataforma
	var os_name = OS.get_name()
	is_mobile = os_name in ["Android", "iOS"]
	is_web = os_name == "Web"
	
	print("Plataforma detectada: ", os_name)
	print("Es móvil: ", is_mobile)
	print("Es web: ", is_web)
	
	# Forzar orientación horizontal en móvil
	if is_mobile:
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
		print("Orientación horizontal forzada")
		
		# FIX CENTRADO MÓVIL: Configurar escalado para centrar el viewport
		get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		get_tree().root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		get_tree().root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
		print("Modo de escalado centrado configurado")
	
	get_viewport().size = Vector2(GAME_WIDTH, GAME_HEIGHT)
	create_menu()

func _input(event):
	# En móvil/web, ignorar teclado (los clics siguen funcionando)
	if is_mobile or is_web:
		return
	
	# Detección de teclado SOLO en PC
	if event is InputEventKey and event.pressed and not event.echo:
		if current_state == State.SHOOTER_TURN or current_state == State.KEEPER_TURN:
			var zone_idx = -1
			match event.keycode:
				KEY_1, KEY_KP_1: zone_idx = 3
				KEY_2, KEY_KP_2: zone_idx = 4
				KEY_3, KEY_KP_3: zone_idx = 5
				KEY_4, KEY_KP_4: zone_idx = 0
				KEY_5, KEY_KP_5: zone_idx = 1
				KEY_6, KEY_KP_6: zone_idx = 2
			if zone_idx != -1:
				select_zone(zone_idx)

# ========================================
# MENÚ PRINCIPAL
# ========================================
func create_menu():
	print("Creando menú...")
	menu_container = Control.new()
	menu_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(menu_container)
	
	var bg = ColorRect.new()
	bg.color = COLOR_GRASS
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_container.add_child(bg)
	
	var panel = Panel.new()
	panel.position = Vector2(340, 150)
	panel.size = Vector2(600, 420)
	menu_container.add_child(panel)
	
	var title = Label.new()
	title.text = "PENALTY FORTUNE"
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(1, 0.8, 0))
	title.position = Vector2(440, 190)
	menu_container.add_child(title)
	
	var subtitle = Label.new()
	subtitle.text = "Juego de Penales por Turnos"
	subtitle.add_theme_font_size_override("font_size", 20)
	subtitle.position = Vector2(490, 250)
	menu_container.add_child(subtitle)
	
	var pvp_btn = Button.new()
	pvp_btn.text = "1 vs 1 (Local)"
	pvp_btn.position = Vector2(440, 310)
	pvp_btn.custom_minimum_size = Vector2(400, 60)
	pvp_btn.add_theme_font_size_override("font_size", 26)
	pvp_btn.pressed.connect(func(): start_game("PVP"))
	menu_container.add_child(pvp_btn)
	
	var cpu_btn = Button.new()
	cpu_btn.text = "vs IA"
	cpu_btn.position = Vector2(440, 395)
	cpu_btn.custom_minimum_size = Vector2(400, 60)
	cpu_btn.add_theme_font_size_override("font_size", 26)
	cpu_btn.pressed.connect(func(): start_game("CPU"))
	menu_container.add_child(cpu_btn)
	
	var rules = Label.new()
	rules.text = "5 penales cada uno\nSi hay empate: Muerte Súbita"
	rules.add_theme_font_size_override("font_size", 18)
	rules.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	rules.position = Vector2(520, 485)
	menu_container.add_child(rules)
	
	# VERSIÓN EN MENÚ - POSICIÓN RELATIVA
	var viewport_size = get_viewport().get_visible_rect().size
	var menu_version_txt = Label.new()
	menu_version_txt.text = "v3.09"
	menu_version_txt.add_theme_font_size_override("font_size", 24)
	menu_version_txt.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	menu_version_txt.position = Vector2(viewport_size.x - 120, viewport_size.y - 120)
	menu_container.add_child(menu_version_txt)
	
	print("Menú creado OK")

# ========================================
# INICIAR JUEGO
# ========================================
func start_game(mode):
	print("Iniciando juego modo:", mode)
	game_mode = mode
	p1_score = 0
	p2_score = 0
	current_round = 1
	p1_is_shooting = true
	is_sudden_death = false
	shooter_choice = -1
	keeper_choice = -1
	
	if menu_container:
		menu_container.queue_free()
	
	create_game_scene()
	start_shooter_turn()

# ========================================
# CREAR ESCENA DE JUEGO - CENTRADO PERFECTO
# ========================================
func create_game_scene():
	print("Creando escena de juego...")
	game_container = Node2D.new()
	add_child(game_container)
	
	# Campo de fondo - Centrado perfectamente
	var field = ColorRect.new()
	field.color = COLOR_GRASS
	field.size = Vector2(GAME_WIDTH, GAME_HEIGHT)
	field.position = Vector2(0, 0)
	game_container.add_child(field)
	
	# Línea de penalty
	var penalty_line = ColorRect.new()
	penalty_line.color = Color.WHITE
	penalty_line.position = Vector2(0, 550)
	penalty_line.size = Vector2(GAME_WIDTH, 4)
	game_container.add_child(penalty_line)
	
	# ARCO - SPRITE (700x350)
	var goal_x = (GAME_WIDTH - GOAL_WIDTH) / 2  # 290
	
	# Cargar sprite del arco
	var arco_texture = load("res://Sprites/arco.png")
	
	if arco_texture == null:
		print("ERROR: No se pudo cargar arco.png")
		create_goal_fallback(goal_x)
	else:
		# Obtener dimensiones reales de la imagen
		var texture_width = arco_texture.get_width()
		var texture_height = arco_texture.get_height()
		print("Arco cargado: ", texture_width, "x", texture_height, " px")
		
		# Crear Sprite2D del arco
		var arco_sprite = Sprite2D.new()
		arco_sprite.texture = arco_texture
		arco_sprite.centered = false  # Posicionar desde esquina superior izquierda
		arco_sprite.position = Vector2(goal_x, 80)  # Esquina superior izquierda
		
		# Escalar con multiplicador para que el BORDE INTERNO de los postes
		# toque las líneas amarillas (compensando el grosor de los postes)
		var scale_multiplier = 1.06  # 6% más grande
		var scale_x = (GOAL_WIDTH / float(texture_width)) * scale_multiplier
		var scale_y = (GOAL_HEIGHT / float(texture_height)) * scale_multiplier
		arco_sprite.scale = Vector2(scale_x, scale_y)
		
		# Calcular dimensiones reales del sprite escalado
		var scaled_width = texture_width * scale_x
		var scaled_height = texture_height * scale_y
		
		# Calcular offset para centrar (el arco es más grande que 700×350)
		var offset_x = (scaled_width - GOAL_WIDTH) / 2
		var offset_y = (scaled_height - GOAL_HEIGHT) / 2
		
		# Posicionar restando el offset para centrar correctamente
		arco_sprite.position = Vector2(goal_x - offset_x, 80 - offset_y)
		
		# Z-index: ENTRE fondo verde (0) y jugadores (3)
		arco_sprite.z_index = 1
		
		game_container.add_child(arco_sprite)
		print("Sprite del arco escalado ", scale_multiplier, "x y centrado - Offset: ", offset_x, ",", offset_y)
		
		# Crear contenedor invisible para las zonas clicables
		goal_frame = Node2D.new()
		goal_frame.position = Vector2(goal_x, 80)
		goal_frame.z_index = 3  # Líneas amarillas visibles siempre
		game_container.add_child(goal_frame)
		
		# Líneas divisorias AMARILLO DORADO (sobre el sprite del arco)
		var zone_width = GOAL_WIDTH / 3.0
		var zone_height = GOAL_HEIGHT / 2.0
		
		var div_v1 = ColorRect.new()
		div_v1.color = Color(0.9, 0.8, 0.2, 1)  # Amarillo dorado
		div_v1.position = Vector2(zone_width, 0)
		div_v1.size = Vector2(3, GOAL_HEIGHT)  # 3px grosor
		goal_frame.add_child(div_v1)
		
		var div_v2 = ColorRect.new()
		div_v2.color = Color(0.9, 0.8, 0.2, 1)  # Amarillo dorado
		div_v2.position = Vector2(zone_width * 2, 0)
		div_v2.size = Vector2(3, GOAL_HEIGHT)  # 3px grosor
		goal_frame.add_child(div_v2)
		
		var div_h = ColorRect.new()
		div_h.color = Color(0.9, 0.8, 0.2, 1)  # Amarillo dorado
		div_h.position = Vector2(0, zone_height)
		div_h.size = Vector2(GOAL_WIDTH, 3)  # 3px grosor
		goal_frame.add_child(div_h)
	
	create_goal_zones()
	create_goal_click_areas()
	
	# JUGADORES - CENTRADOS PERFECTAMENTE
	var center_x = GAME_WIDTH / 2  # 640
	var player_sprite_x = center_x - 30  # 610 (sprite de 60px)
	
	keeper_sprite = ColorRect.new()
	keeper_sprite.color = COLOR_P2
	keeper_sprite.size = Vector2(60, 80)
	keeper_sprite.position = Vector2(player_sprite_x, 300)
	keeper_sprite.z_index = 2  # Detrás de líneas amarillas (dentro del arco)
	keeper_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_container.add_child(keeper_sprite)
	
	keeper_label = Label.new()
	keeper_label.add_theme_font_size_override("font_size", 24)
	keeper_label.add_theme_color_override("font_color", Color.WHITE)
	keeper_label.position = Vector2(center_x - 10, 328)
	keeper_label.z_index = 2  # Sobre el arquero (keeper_sprite también Z=2)
	game_container.add_child(keeper_label)
	
	player_sprite = ColorRect.new()
	player_sprite.color = COLOR_P1
	player_sprite.size = Vector2(60, 80)
	player_sprite.position = Vector2(player_sprite_x, 500)
	player_sprite.z_index = 5  # Más cerca de la cámara (adelante de todo)
	game_container.add_child(player_sprite)
	
	player_label = Label.new()
	player_label.add_theme_font_size_override("font_size", 24)
	player_label.add_theme_color_override("font_color", Color.WHITE)
	player_label.position = Vector2(center_x - 10, 528)
	player_label.z_index = 5  # Sobre el pateador (player_sprite también Z=5)
	game_container.add_child(player_label)
	
	# PELOTA - Sprite animado
	create_soccer_ball(center_x, 590)
	
	print("Escena creada, creando UI...")
	create_game_ui()
	print("UI creada OK")

# ========================================
# CREAR PELOTA DE FÚTBOL - SISTEMA DE 2 SPRITES
# ========================================
func create_soccer_ball(x: float, y: float):
	# Cargar ambos sprites
	var texture_ground_sheet = load("res://Sprites/ball_ground.png")
	var texture_air_sheet = load("res://Sprites/ball_air.png")
	
	if texture_ground_sheet == null or texture_air_sheet == null:
		print("ERROR: No se pudieron cargar los sprites de pelota")
		create_soccer_ball_fallback(x, y)
		return
	
	# Crear AtlasTextures para el primer frame de cada sprite
	var frame_width_ground = texture_ground_sheet.get_width() / 4
	var frame_height_ground = texture_ground_sheet.get_height()
	
	var frame_width_air = texture_air_sheet.get_width() / 4
	var frame_height_air = texture_air_sheet.get_height()
	
	# Atlas para pelota CON sombra (ground)
	var atlas_ground = AtlasTexture.new()
	atlas_ground.atlas = texture_ground_sheet
	atlas_ground.region = Rect2(0, 0, frame_width_ground, frame_height_ground)
	ball_texture_ground = atlas_ground
	
	# Atlas para pelota SIN sombra (air)
	var atlas_air = AtlasTexture.new()
	atlas_air.atlas = texture_air_sheet
	atlas_air.region = Rect2(0, 0, frame_width_air, frame_height_air)
	ball_texture_air = atlas_air
	
	# Crear Sprite2D
	ball_sprite = Sprite2D.new()
	ball_sprite.position = Vector2(x, y)
	ball_sprite.texture = ball_texture_ground  # Inicialmente CON sombra
	ball_sprite.z_index = 4  # Adelante de líneas, detrás del pateador
	
	# Escalar a tamaño apropiado (48x48 px aprox)
	var scale_factor = 48.0 / frame_width_ground
	ball_sprite.scale = Vector2(scale_factor, scale_factor)
	
	game_container.add_child(ball_sprite)
	print("Pelota con sistema de 2 sprites creada correctamente")

# Fallback si no se puede cargar el sprite
func create_soccer_ball_fallback(x: float, y: float):
	print("Usando pelota fallback (ColorRect)")
	ball_sprite = ColorRect.new()
	ball_sprite.color = Color.WHITE
	ball_sprite.size = Vector2(48, 48)
	ball_sprite.position = Vector2(x - 24, y - 24)
	game_container.add_child(ball_sprite)
	
	var center_patch = ColorRect.new()
	center_patch.color = Color.BLACK
	center_patch.size = Vector2(16, 16)
	center_patch.position = Vector2(16, 16)
	ball_sprite.add_child(center_patch)

# Fallback si no se puede cargar el sprite del arco
func create_goal_fallback(goal_x: float):
	print("Usando arco fallback (ColorRect)")
	goal_frame = Node2D.new()
	goal_frame.position = Vector2(goal_x, 80)
	game_container.add_child(goal_frame)
	
	# Fondo gris del arco
	var goal_bg = ColorRect.new()
	goal_bg.color = COLOR_GOAL
	goal_bg.size = Vector2(GOAL_WIDTH, GOAL_HEIGHT)
	goal_frame.add_child(goal_bg)
	
	# Postes blancos
	var post_left = ColorRect.new()
	post_left.color = Color.WHITE
	post_left.size = Vector2(12, GOAL_HEIGHT)
	goal_frame.add_child(post_left)
	
	var post_right = ColorRect.new()
	post_right.color = Color.WHITE
	post_right.position = Vector2(GOAL_WIDTH - 12, 0)
	post_right.size = Vector2(12, GOAL_HEIGHT)
	goal_frame.add_child(post_right)
	
	var crossbar = ColorRect.new()
	crossbar.color = Color.WHITE
	crossbar.size = Vector2(GOAL_WIDTH, 12)
	goal_frame.add_child(crossbar)
	
	# Líneas divisorias amarillas
	var zone_width = GOAL_WIDTH / 3.0
	var zone_height = GOAL_HEIGHT / 2.0
	
	var div_v1 = ColorRect.new()
	div_v1.color = Color(0.9, 0.8, 0.2, 1)
	div_v1.position = Vector2(zone_width, 0)
	div_v1.size = Vector2(3, GOAL_HEIGHT)
	goal_frame.add_child(div_v1)
	
	var div_v2 = ColorRect.new()
	div_v2.color = Color(0.9, 0.8, 0.2, 1)
	div_v2.position = Vector2(zone_width * 2, 0)
	div_v2.size = Vector2(3, GOAL_HEIGHT)
	goal_frame.add_child(div_v2)
	
	var div_h = ColorRect.new()
	div_h.color = Color(0.9, 0.8, 0.2, 1)
	div_h.position = Vector2(0, zone_height)
	div_h.size = Vector2(GOAL_WIDTH, 3)
	goal_frame.add_child(div_h)

func create_goal_zones():
	var zone_width = GOAL_WIDTH / 3.0
	var zone_height = GOAL_HEIGHT / 2.0
	
	for row in range(2):
		for col in range(3):
			var zone = {
				"x": col * zone_width,
				"y": row * zone_height,
				"width": zone_width,
				"height": zone_height,
				"center": Vector2(col * zone_width + zone_width/2, row * zone_height + zone_height/2)
			}
			goal_zones.append(zone)

func create_goal_click_areas():
	for i in range(6):
		var zone = goal_zones[i]
		
		var click_area = Control.new()
		click_area.position = Vector2(zone["x"], zone["y"])
		click_area.size = Vector2(zone["width"], zone["height"])
		click_area.mouse_filter = Control.MOUSE_FILTER_STOP
		goal_frame.add_child(click_area)
		
		var highlight = ColorRect.new()
		highlight.color = Color(1, 1, 0, 0.3)
		highlight.size = Vector2(zone["width"], zone["height"])
		highlight.visible = false
		highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
		click_area.add_child(highlight)
		
		var zone_idx = i
		click_area.mouse_entered.connect(func(): _on_goal_zone_hover(zone_idx, true))
		click_area.mouse_exited.connect(func(): _on_goal_zone_hover(zone_idx, false))
		click_area.gui_input.connect(func(event): _on_goal_zone_click(event, zone_idx))
		
		goal_click_areas.append(click_area)
		goal_highlights.append(highlight)

func _on_goal_zone_hover(zone_idx: int, is_hovering: bool):
	if zone_idx < goal_highlights.size():
		goal_highlights[zone_idx].visible = is_hovering
		
		# FIX MÓVIL: Timer para ocultar highlight automáticamente después de 1 segundo
		if is_hovering:
			# Cancelar timer anterior si existe
			if zone_idx < highlight_timers.size() and highlight_timers[zone_idx] != null:
				highlight_timers[zone_idx].stop()
				highlight_timers[zone_idx].queue_free()
				highlight_timers[zone_idx] = null
			
			# Crear nuevo timer (0.5 segundos)
			var timer = Timer.new()
			timer.wait_time = 0.5
			timer.one_shot = true
			timer.timeout.connect(func():
				if zone_idx < goal_highlights.size():
					goal_highlights[zone_idx].visible = false
				timer.queue_free()
				if zone_idx < highlight_timers.size():
					highlight_timers[zone_idx] = null
			)
			add_child(timer)
			timer.start()
			
			# Guardar referencia al timer
			while highlight_timers.size() <= zone_idx:
				highlight_timers.append(null)
			highlight_timers[zone_idx] = timer

func _on_goal_zone_click(event: InputEvent, zone_idx: int):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if current_state == State.SHOOTER_TURN or current_state == State.KEEPER_TURN:
			select_zone(zone_idx)

func set_goal_areas_enabled(enabled: bool):
	for area in goal_click_areas:
		area.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
	if not enabled:
		for highlight in goal_highlights:
			highlight.visible = false

# ========================================
# UI DEL JUEGO
# ========================================
func create_game_ui():
	print("  Creando UI game_container...")
	
	# Marcador
	score_label = Label.new()
	score_label.position = Vector2(380, 20)
	score_label.add_theme_font_size_override("font_size", 32)
	score_label.add_theme_color_override("font_color", Color.WHITE)
	game_container.add_child(score_label)
	print("  Score label agregado")
	
	# Ronda
	info_label = Label.new()
	info_label.position = Vector2(620, 24)
	info_label.add_theme_font_size_override("font_size", 26)
	info_label.add_theme_color_override("font_color", Color.YELLOW)
	game_container.add_child(info_label)
	print("  Info label agregado")
	
	# Mensaje de turno (SIN EMOJIS)
	turn_indicator_label = Label.new()
	turn_indicator_label.position = Vector2(530, 450)
	turn_indicator_label.add_theme_font_size_override("font_size", 32)
	turn_indicator_label.add_theme_color_override("font_color", Color.WHITE)
	game_container.add_child(turn_indicator_label)
	print("  Turn label agregado")
	
	# BOTÓN SALIR - POSICIÓN RELATIVA AL VIEWPORT
	var viewport_size = get_viewport().get_visible_rect().size
	var exit_x = 50
	var exit_y = viewport_size.y - 120
	
	var exit_bg = ColorRect.new()
	exit_bg.color = Color(0.8, 0.1, 0.1, 0.9)
	exit_bg.position = Vector2(exit_x, exit_y)
	exit_bg.size = Vector2(120, 50)
	game_container.add_child(exit_bg)
	print("  Exit button BG agregado en Y=", exit_y)
	
	var exit_label = Label.new()
	exit_label.text = "SALIR"
	exit_label.position = Vector2(exit_x + 15, exit_y + 10)
	exit_label.add_theme_font_size_override("font_size", 28)
	exit_label.add_theme_color_override("font_color", Color.WHITE)
	game_container.add_child(exit_label)
	print("  Exit label agregado")
	
	# ÁREA CLICABLE para SALIR
	var exit_area = Control.new()
	exit_area.position = Vector2(exit_x, exit_y)
	exit_area.size = Vector2(120, 50)
	exit_area.mouse_filter = Control.MOUSE_FILTER_STOP
	exit_area.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			print("SALIR clickeado!")
			return_to_menu()
	)
	game_container.add_child(exit_area)
	print("  Exit área clicable agregada")
	
	# VERSIÓN - POSICIÓN RELATIVA AL VIEWPORT
	var version_x = viewport_size.x - 120
	var version_y = viewport_size.y - 120
	
	var version_txt = Label.new()
	version_txt.text = "v3.09"
	version_txt.position = Vector2(version_x, version_y)
	version_txt.add_theme_font_size_override("font_size", 24)
	version_txt.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	game_container.add_child(version_txt)
	print("  Version text agregado en X=", version_x, " Y=", version_y)
	
	# Overlay de resultado
	result_overlay = ColorRect.new()
	result_overlay.color = Color(0, 0, 0, 0.7)
	result_overlay.size = Vector2(GAME_WIDTH, GAME_HEIGHT)
	result_overlay.visible = false
	result_overlay.z_index = 6  # Adelante de todo
	game_container.add_child(result_overlay)
	print("  Result overlay agregado")
	
	var result_text = Label.new()
	result_text.name = "ResultText"
	result_text.position = Vector2(440, 300)
	result_text.add_theme_font_size_override("font_size", 64)
	result_text.add_theme_color_override("font_color", Color.YELLOW)
	result_text.z_index = 6  # Adelante de todo
	result_overlay.add_child(result_text)
	print("  Result text agregado")
	
	update_ui()
	print("  UI actualizada")

# ========================================
# LÓGICA DE TURNOS
# ========================================
func start_shooter_turn():
	current_state = State.SHOOTER_TURN
	shooter_choice = -1
	keeper_choice = -1
	
	# FIX MÓVIL: Ocultar highlights y limpiar timers del turno anterior
	for highlight in goal_highlights:
		highlight.visible = false
	for timer in highlight_timers:
		if timer != null:
			timer.stop()
			timer.queue_free()
	highlight_timers.clear()
	
	# RESTAURAR SPRITE CON SOMBRA (pelota en el suelo)
	if ball_texture_ground != null and ball_sprite != null:
		ball_sprite.texture = ball_texture_ground
	
	var center_x = GAME_WIDTH / 2
	var player_sprite_x = center_x - 30
	
	if p1_is_shooting:
		player_sprite.color = COLOR_P1
		keeper_sprite.color = COLOR_P2
		player_label.text = "P1"
		keeper_label.text = "P2" if game_mode == "PVP" else "iA"
	else:
		player_sprite.color = COLOR_P2
		keeper_sprite.color = COLOR_P1
		player_label.text = "P2" if game_mode == "PVP" else "iA"
		keeper_label.text = "P1"
	
	keeper_sprite.position = Vector2(player_sprite_x, 300)
	keeper_label.position = Vector2(center_x - 10, 328)
	ball_sprite.position = Vector2(center_x - 20, 590)
	player_label.position = Vector2(center_x - 10, 528)
	
	if not p1_is_shooting and game_mode == "CPU":
		turn_indicator_label.text = ""
		set_goal_areas_enabled(false)
		await get_tree().create_timer(1.0).timeout
		shooter_choice = randi() % 6
		start_keeper_turn()
	else:
		set_goal_areas_enabled(true)
		update_ui()

func select_zone(zone_idx):
	# FIX: Ocultar TODOS los highlights inmediatamente (móvil Android)
	for highlight in goal_highlights:
		highlight.visible = false
	
	if current_state == State.SHOOTER_TURN:
		shooter_choice = zone_idx
		set_goal_areas_enabled(false)
		start_keeper_turn()
	elif current_state == State.KEEPER_TURN:
		keeper_choice = zone_idx
		set_goal_areas_enabled(false)
		execute_penalty()

func start_keeper_turn():
	current_state = State.KEEPER_TURN
	
	# FIX MÓVIL: Ocultar highlights y limpiar timers del turno anterior
	for highlight in goal_highlights:
		highlight.visible = false
	for timer in highlight_timers:
		if timer != null:
			timer.stop()
			timer.queue_free()
	highlight_timers.clear()
	
	if p1_is_shooting and game_mode == "CPU":
		set_goal_areas_enabled(false)
		await get_tree().create_timer(0.8).timeout
		keeper_choice = randi() % 6
		execute_penalty()
	elif not p1_is_shooting and game_mode == "CPU":
		set_goal_areas_enabled(true)
		update_ui()
	else:
		set_goal_areas_enabled(true)
		update_ui()

func execute_penalty():
	current_state = State.ANIMATING
	var is_goal = (shooter_choice != keeper_choice)
	animate_penalty(shooter_choice, keeper_choice, is_goal)

func animate_penalty(shoot_zone, keep_zone, is_goal):
	var tween = create_tween()
	tween.set_parallel(true)
	
	# CAMBIAR A SPRITE SIN SOMBRA (pelota volando)
	if ball_texture_air != null:
		ball_sprite.texture = ball_texture_air
		print("Pelota cambiada a sprite SIN sombra (volando)")
	
	var keeper_pos = goal_frame.position + goal_zones[keep_zone]["center"] - Vector2(30, 40)
	tween.tween_property(keeper_sprite, "position", keeper_pos, 0.4)
	
	var keeper_label_pos = keeper_pos + Vector2(20, 28)
	tween.tween_property(keeper_label, "position", keeper_label_pos, 0.4)
	
	var ball_target = goal_frame.position + goal_zones[shoot_zone]["center"] - Vector2(20, 20)
	tween.tween_property(ball_sprite, "position", ball_target, 0.5)
	
	tween.set_parallel(false)
	tween.tween_callback(func(): 
		# VOLVER A SPRITE CON SOMBRA después de mostrar resultado
		show_result(is_goal)
	)

func show_result(is_goal):
	current_state = State.ROUND_RESULT
	
	if is_goal:
		if p1_is_shooting:
			p1_score += 1
		else:
			p2_score += 1
	
	result_overlay.visible = true
	var result_text = result_overlay.get_node("ResultText")
	
	if is_goal:
		result_text.text = "¡GOL!"
		result_text.add_theme_color_override("font_color", Color.GREEN)
	else:
		result_text.text = "¡ATAJADO!"
		result_text.add_theme_color_override("font_color", Color.RED)
	
	update_ui()
	await get_tree().create_timer(2.0).timeout
	next_turn()

func next_turn():
	result_overlay.visible = false
	p1_is_shooting = !p1_is_shooting
	
	if p1_is_shooting:
		current_round += 1
	
	if check_game_end():
		end_game()
	else:
		start_shooter_turn()

func check_game_end():
	if is_sudden_death:
		if p1_is_shooting and p1_score != p2_score:
			return true
		return false
	
	var p1_penalties_taken = ceil(current_round - (0.5 if p1_is_shooting else 0))
	var p2_penalties_taken = ceil(current_round - (0.5 if not p1_is_shooting else 0))
	
	var p1_penalties_left = max_penalties - p1_penalties_taken
	var p2_penalties_left = max_penalties - p2_penalties_taken
	
	var p1_max_possible = p1_score + p1_penalties_left
	var p2_max_possible = p2_score + p2_penalties_left
	
	if p1_score > p2_max_possible:
		return true
	if p2_score > p1_max_possible:
		return true
	
	if p1_penalties_taken >= max_penalties and p2_penalties_taken >= max_penalties:
		if p1_score != p2_score:
			return true
		else:
			is_sudden_death = true
			current_round = 1
			return false
	
	return false

func end_game():
	current_state = State.GAME_END
	result_overlay.visible = true
	var result_text = result_overlay.get_node("ResultText")
	
	if p1_score > p2_score:
		result_text.text = "¡JUGADOR 1\nGANA!"
	elif p2_score > p1_score:
		var winner = "JUGADOR 2" if game_mode == "PVP" else "iA"
		result_text.text = "¡%s\nGANA!" % winner
	else:
		result_text.text = "¡EMPATE!"
	
	result_text.add_theme_color_override("font_color", Color.YELLOW)
	await get_tree().create_timer(3.0).timeout
	return_to_menu()

func return_to_menu():
	if game_container:
		game_container.queue_free()
	get_tree().reload_current_scene()

func update_ui():
	if game_mode == "CPU":
		score_label.text = "(P1) %d - %d (iA)" % [p1_score, p2_score]
	else:
		score_label.text = "(P1) %d - %d (P2)" % [p1_score, p2_score]
	
	if is_sudden_death:
		info_label.text = "⚡ MUERTE SÚBITA ⚡"
	else:
		info_label.text = "Ronda: %d/%d" % [current_round, max_penalties]
	
	# Textos SIN EMOJIS (fix para web)
	if current_state == State.SHOOTER_TURN:
		var shooter = "P1" if p1_is_shooting else "P2"
		turn_indicator_label.text = "Dispara: %s" % shooter
	elif current_state == State.KEEPER_TURN:
		var keeper = "P2" if p1_is_shooting else "P1"
		turn_indicator_label.text = "Tapa: %s" % keeper
	else:
		turn_indicator_label.text = ""
