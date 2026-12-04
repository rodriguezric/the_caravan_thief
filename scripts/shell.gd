class_name Shell
extends Control
## The window. The game itself always renders at 320x180 inside a SubViewport;
## the shell scales that picture up (whole-number steps where it fits, so the
## pixels stay square) and centres it. Whatever window space is left over (the
## side bars on wide phones) belongs to the touch controls, which draw at full
## window resolution around (or over) the game.

const GAME_SIZE := Vector2i(320, 180)

var viewport: SubViewport
var screen: TextureRect
var touch: TouchControls
## Where the game picture sits in the window, and how many window pixels make
## one game pixel.
var game_rect := Rect2()
var game_scale := 1.0
## The frame around the picture (Display: Ink or Black on desktop).
var bg: ColorRect


func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    Game.shell = self
    bg = ColorRect.new()
    bg.color = Pal.INK
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(bg)
    viewport = SubViewport.new()
    viewport.size = GAME_SIZE
    viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
    viewport.snap_2d_transforms_to_pixel = true
    viewport.snap_2d_vertices_to_pixel = true
    viewport.audio_listener_enable_2d = true
    add_child(viewport)
    screen = TextureRect.new()
    screen.texture = viewport.get_texture()
    screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    screen.stretch_mode = TextureRect.STRETCH_SCALE
    screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(screen)
    viewport.add_child(load("res://scenes/main.tscn").instantiate())
    touch = TouchControls.new()
    add_child(touch)
    get_viewport().size_changed.connect(_layout)
    # the root window outlives a reloaded shell (quit to title): connect once
    if not get_viewport().size_changed.is_connected(Fullscreen.sync):
        get_viewport().size_changed.connect(Fullscreen.sync)
    _layout()


func _layout() -> void:
    var win := get_viewport_rect().size
    var fit := minf(win.x / GAME_SIZE.x, win.y / GAME_SIZE.y)
    # whole-number scaling keeps every pixel the same size; only fall back to a
    # fractional fit when whole numbers would waste a lot of the screen
    var whole := floorf(fit)
    # desktop "Fill" scaling (Display) always fills, keeping the shape
    game_scale = whole if Display.sharp() and whole >= 1.0 and whole / fit >= 0.88 else fit
    bg.color = Display.border_color()
    var sz := Vector2(GAME_SIZE) * game_scale
    game_rect = Rect2(((win - sz) / 2.0).round(), sz.round())
    screen.position = game_rect.position
    screen.size = game_rect.size
    if touch:
        touch.relayout()


func relayout() -> void:
    _layout()


func to_game(window_pos: Vector2) -> Vector2:
    ## Window coordinates -> game (320x180) coordinates.
    return (window_pos - game_rect.position) / game_scale


func _process(_delta: float) -> void:
    Fullscreen.guard_alt_enter()


func _input(event: InputEvent) -> void:
    ## F11 / Alt+Enter toggle fullscreen everywhere (and aren't passed on, so
    ## Enter doesn't also confirm). Any press carries a remembered web
    ## fullscreen. The game picture gets no mouse events of its own, so clicks
    ## and hovers go to the "mouse_buttons" group here.
    if event is InputEventKey and event.pressed and not event.echo:
        Fullscreen.on_user_input()
        if event.keycode == KEY_F11 or (event.alt_pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER]):
            Fullscreen.toggle()
            get_viewport().set_input_as_handled()
    elif event is InputEventJoypadButton and event.pressed:
        Fullscreen.on_user_input()
    elif event is InputEventMouseButton:
        if event.pressed:
            Fullscreen.on_user_input()
        if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            var b := _mouse_button(to_game(event.position))
            if b:
                b.press()
                get_viewport().set_input_as_handled()
    elif event is InputEventMouseMotion:
        var b := _mouse_button(to_game(event.position))
        for n in get_tree().get_nodes_in_group("mouse_buttons"):
            n.set_hover(n == b)


func _mouse_button(p: Vector2) -> Control:
    for n in get_tree().get_nodes_in_group("mouse_buttons"):
        var c := n as Control
        if c and c.is_visible_in_tree() and c.get_global_rect().has_point(p):
            return c
    return null
