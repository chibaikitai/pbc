class_name PhoneClipsView
extends Control
## The Clips app on the phone (Screen 11, #12): a full-screen, vertical short-video feed.
## Each post is a picture that slowly zooms like a playing clip, with the creator, caption,
## music line and like / comment / share counts on top. The rules (which post, likes) live
## in PhoneFeed; Smartphone owns this view, feeds it the actions and plays the sounds.
## Built in code and sized in phone units (1/100 of the phone's height), like Smartphone.

const ICON_DIR: String = "res://assets/icons/phone/clips/"
## One loop of a "clip": the picture zooms in and the progress bar fills, then it loops.
const CLIP_SECONDS: float = 9.0
const ZOOM_FROM: float = 1.03
const ZOOM_TO: float = 1.13
const SWIPE_TIME: float = 0.24
const LIKE_COLOR: Color = Color(1.0, 0.24, 0.42)
const TEXT_COLOR: Color = Color(1, 1, 1)
const MUTED_COLOR: Color = Color(1, 1, 1, 0.62)
## Music line scroll speed, in phone units per second.
const MARQUEE_SPEED: float = 6.0
const MARQUEE_GAP: String = "        "

## Turn off for tests: changes are then immediate.
var animate: bool = true
var feed: PhoneFeed

var _u: float = 2.5
var _time: float = 0.0
var _marquee: float = 0.0
var _disc_angle: float = 0.0
## Width of one copy of the music line (text + gap); measured on first use.
var _music_cycle: float = 0.0
var _fonts: Dictionary[Label, float] = {}
var _textures: Dictionary[String, Texture2D] = {}
var _swipe_tween: Tween
var _like_tween: Tween

var content: Control
var art: TextureRect
var handle_label: Label
var caption_label: Label
var music_label: Label
var like_label: Label
var comment_label: Label
var share_label: Label
var heart_icon: TextureRect
var burst: TextureRect

var _top_shade: TextureRect
var _bottom_shade: TextureRect
var _tabs: HBoxContainer
var _tab_underline: ColorRect
var _info: VBoxContainer
var _music_row: HBoxContainer
var _music_icon: TextureRect
var _music_clip: Control
var _actions: VBoxContainer
var _avatar: Panel
var _avatar_letter: Label
var _avatar_plus: Panel
var _action_icons: Array[TextureRect] = []
var _disc: Control
var _progress_back: ColorRect
var _progress_fill: ColorRect


func _init(phone_feed: PhoneFeed) -> void:
	feed = phone_feed
	name = "ClipsView"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	set_process(false)


# --- Public API (called by Smartphone) ---------------------------------------------------

## Shows the current post. direction: +1 came from below (next), -1 from above, 0 no swipe.
func show_post(direction: int) -> void:
	var id: String = feed.current_id()
	art.texture = _post_texture(id)
	handle_label.text = GameText.format("phone.clips.handle", [GameText.get_text("phone.clips.%s.user" % id)])
	caption_label.text = GameText.get_text("phone.clips.%s.caption" % id)
	# The music line scrolls: the text twice, so the second copy follows the first.
	var music: String = GameText.get_text("phone.clips.%s.music" % id) + MARQUEE_GAP
	music_label.text = music + music
	_music_cycle = 0.0
	comment_label.text = PhoneFeed.format_count(feed.comment_count(id))
	share_label.text = PhoneFeed.format_count(feed.share_count(id))
	_avatar_letter.text = GameText.get_text("phone.clips.%s.user" % id).left(1).to_upper()
	_style_avatar(PhoneFeed.COLORS.get(id, Color.GRAY))
	_refresh_like()
	_time = 0.0
	_marquee = 0.0
	_update_motion()
	_kill(_swipe_tween)
	content.position.y = 0.0
	content.modulate.a = 1.0
	if direction == 0 or not _can_animate():
		return
	content.position.y = direction * size.y * 0.3
	content.modulate.a = 0.15
	_swipe_tween = create_tween().set_parallel(true)
	_swipe_tween.tween_property(content, "position:y", 0.0, SWIPE_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_swipe_tween.tween_property(content, "modulate:a", 1.0, SWIPE_TIME * 0.8)


## Likes or unlikes the current post, with a heart burst when it becomes liked.
func toggle_like() -> bool:
	var now_liked: bool = feed.toggle_like()
	_refresh_like()
	_kill(_like_tween)
	burst.visible = false
	heart_icon.scale = Vector2.ONE
	if not _can_animate():
		return now_liked
	_like_tween = create_tween().set_parallel(true)
	heart_icon.pivot_offset = heart_icon.size * 0.5
	_like_tween.tween_property(heart_icon, "scale", Vector2.ONE * 1.35, 0.1)
	_like_tween.chain().tween_property(heart_icon, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if now_liked:
		burst.visible = true
		burst.pivot_offset = burst.size * 0.5
		burst.scale = Vector2.ONE * 0.3
		burst.modulate.a = 1.0
		burst.rotation = randf_range(-0.25, 0.25)
		var pop: Tween = create_tween()
		pop.tween_property(burst, "scale", Vector2.ONE * 1.15, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pop.tween_property(burst, "scale", Vector2.ONE, 0.1)
		pop.tween_interval(0.25)
		pop.tween_property(burst, "modulate:a", 0.0, 0.25)
		pop.tween_callback(burst.hide)
	return now_liked


## Starts or stops the motion (zoom, progress, music line, disc) while the app is on screen.
func set_active(on: bool) -> void:
	set_process(on and animate)
	if not on:
		_kill(_swipe_tween)
		_kill(_like_tween)
		burst.visible = false
		heart_icon.scale = Vector2.ONE


## Resizes everything for a phone unit of `unit` pixels.
func apply_unit(unit: float) -> void:
	_u = unit
	_music_cycle = 0.0
	for label: Label in _fonts:
		label.add_theme_font_size_override("font_size", maxi(8, roundi(_fonts[label] * _u)))
		label.add_theme_constant_override("shadow_offset_x", _px(0.25))
		label.add_theme_constant_override("shadow_offset_y", _px(0.3))
	_top_shade.offset_bottom = 18.0 * _u
	_bottom_shade.offset_top = -62.0 * _u
	_tabs.offset_top = 7.4 * _u
	_tabs.offset_bottom = 13.0 * _u
	_tabs.add_theme_constant_override("separation", _px(4.0))
	_tab_underline.custom_minimum_size = Vector2(_px(7.0), _px(0.6))
	# Leave room for the footer hints at the bottom and the action column on the right.
	_info.offset_left = 3.6 * _u
	_info.offset_right = -14.0 * _u
	_info.offset_bottom = -14.6 * _u
	_info.offset_top = _info.offset_bottom
	_info.add_theme_constant_override("separation", _px(0.9))
	_music_row.add_theme_constant_override("separation", _px(1.0))
	_music_icon.custom_minimum_size = Vector2(_px(3.4), _px(3.4))
	_music_clip.custom_minimum_size = Vector2(0, _px(4.2))
	_actions.offset_left = -12.6 * _u
	_actions.offset_right = -1.2 * _u
	_actions.offset_bottom = -15.0 * _u
	_actions.add_theme_constant_override("separation", _px(0.4))
	_avatar.custom_minimum_size = Vector2(_px(8.4), _px(8.4))
	_avatar_plus.size = Vector2(_px(3.2), _px(3.2))
	_avatar_plus.position = Vector2(_px(4.2) - _px(1.6), _px(8.4) - _px(1.6))
	var plus_style: StyleBoxFlat = _circle(LIKE_COLOR)
	_avatar_plus.add_theme_stylebox_override("panel", plus_style)
	for icon: TextureRect in _action_icons:
		icon.custom_minimum_size = Vector2(_px(6.6), _px(6.6))
	for gap: Control in _actions.get_children().filter(func(c: Node) -> bool: return c.name.begins_with("Gap")):
		gap.custom_minimum_size.y = _px(1.6)
	_disc.custom_minimum_size = Vector2(_px(7.4), _px(7.4))
	_progress_back.offset_top = -12.9 * _u
	_progress_back.offset_bottom = -12.9 * _u + _px(0.45)
	_progress_back.offset_left = 3.6 * _u
	_progress_back.offset_right = -3.6 * _u
	burst.offset_left = -14.0 * _u
	burst.offset_right = 14.0 * _u
	burst.offset_top = -16.0 * _u
	burst.offset_bottom = 12.0 * _u
	if feed != null:
		_style_avatar(PhoneFeed.COLORS.get(feed.current_id(), Color.GRAY))
	_update_motion()


# --- Motion ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time = fmod(_time + delta, CLIP_SECONDS)
	_marquee += delta * MARQUEE_SPEED * _u
	_disc_angle = fmod(_disc_angle + delta * 1.6, TAU)
	_update_motion()


## Zoom of the picture, progress bar, music line scroll and the spinning disc.
func _update_motion() -> void:
	if art == null:
		return
	var t: float = _time / CLIP_SECONDS
	art.pivot_offset = art.size * Vector2(0.5, 0.42)
	art.scale = Vector2.ONE * lerpf(ZOOM_FROM, ZOOM_TO, ease(t, -1.6))
	_progress_fill.size = Vector2(_progress_back.size.x * t, _progress_back.size.y)
	if _music_cycle <= 0.0:
		_music_cycle = music_label.get_minimum_size().x * 0.5
	music_label.position.x = -fmod(_marquee, maxf(_music_cycle, 1.0))
	_disc.queue_redraw()


func _can_animate() -> bool:
	return animate and is_inside_tree()


func _kill(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()


# --- Building ----------------------------------------------------------------------------

func _build() -> void:
	var back: ColorRect = ColorRect.new()
	back.color = Color(0.02, 0.02, 0.03)
	_fill(back)
	add_child(back)

	content = Control.new()
	content.name = "Content"
	_fill(content)
	add_child(content)

	art = TextureRect.new()
	art.name = "Art"
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_fill(art)
	content.add_child(art)

	_top_shade = _shade(Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.0))
	_top_shade.set_anchors_preset(Control.PRESET_TOP_WIDE)
	content.add_child(_top_shade)
	_bottom_shade = _shade(Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.94))
	# Darken quickly at first, so the caption stays readable on bright pictures.
	var bottom_gradient: Gradient = (_bottom_shade.texture as GradientTexture2D).gradient
	bottom_gradient.add_point(0.45, Color(0, 0, 0, 0.72))
	_bottom_shade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	content.add_child(_bottom_shade)

	_build_info()
	_build_actions()

	# The tabs, the progress bar and the like burst stay put while the posts swipe.
	_tabs = HBoxContainer.new()
	_tabs.name = "Tabs"
	_tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	_tabs.set_anchors_preset(Control.PRESET_TOP_WIDE)
	add_child(_tabs)
	_tabs.add_child(_label(GameText.get_text("phone.clips.tab_following"), 3.6, MUTED_COLOR))
	var for_you: VBoxContainer = VBoxContainer.new()
	for_you.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for_you.add_theme_constant_override("separation", 0)
	_tabs.add_child(for_you)
	for_you.add_child(_label(GameText.get_text("phone.clips.tab_for_you"), 3.6, TEXT_COLOR))
	_tab_underline = ColorRect.new()
	_tab_underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_underline.color = TEXT_COLOR
	_tab_underline.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for_you.add_child(_tab_underline)

	_progress_back = ColorRect.new()
	_progress_back.name = "Progress"
	_progress_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_back.color = Color(1, 1, 1, 0.22)
	_progress_back.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	add_child(_progress_back)
	_progress_fill = ColorRect.new()
	_progress_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_fill.color = Color(1, 1, 1, 0.9)
	_progress_back.add_child(_progress_fill)

	burst = _icon("ui_heart.svg")
	burst.name = "Burst"
	burst.self_modulate = LIKE_COLOR
	burst.visible = false
	burst.set_anchors_preset(Control.PRESET_CENTER)
	add_child(burst)


func _build_info() -> void:
	_info = VBoxContainer.new()
	_info.name = "Info"
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.alignment = BoxContainer.ALIGNMENT_END
	_info.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_info.grow_vertical = Control.GROW_DIRECTION_BEGIN
	content.add_child(_info)
	handle_label = _label("", 3.9, TEXT_COLOR)
	_info.add_child(handle_label)
	caption_label = _label("", 3.25, Color(1, 1, 1, 0.93))
	caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption_label.max_lines_visible = 5
	caption_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_info.add_child(caption_label)
	_music_row = HBoxContainer.new()
	_music_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.add_child(_music_row)
	_music_icon = _icon("ui_music.svg")
	_music_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_music_row.add_child(_music_icon)
	_music_clip = Control.new()
	_music_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_music_clip.clip_contents = true
	_music_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_music_row.add_child(_music_clip)
	music_label = _label("", 3.0, TEXT_COLOR)
	_music_clip.add_child(music_label)


func _build_actions() -> void:
	_actions = VBoxContainer.new()
	_actions.name = "Actions"
	_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_actions.alignment = BoxContainer.ALIGNMENT_END
	_actions.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	content.add_child(_actions)

	var avatar_holder: CenterContainer = CenterContainer.new()
	avatar_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_actions.add_child(avatar_holder)
	_avatar = Panel.new()
	_avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar_holder.add_child(_avatar)
	_avatar_letter = _label("", 4.2, TEXT_COLOR)
	_avatar_letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_avatar_letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_avatar_letter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_avatar.add_child(_avatar_letter)
	_avatar_plus = Panel.new()
	_avatar_plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar.add_child(_avatar_plus)
	_actions.add_child(_gap())

	heart_icon = _icon("ui_heart.svg")
	like_label = _action("ui_heart.svg", heart_icon)
	comment_label = _action("ui_comment.svg", null)
	share_label = _action("ui_share.svg", null)

	var disc_holder: CenterContainer = CenterContainer.new()
	disc_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_actions.add_child(disc_holder)
	_disc = Control.new()
	_disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_disc.draw.connect(_draw_disc)
	disc_holder.add_child(_disc)


## One action: an icon with its count below. Returns the count label.
func _action(icon_file: String, icon: TextureRect) -> Label:
	var holder: VBoxContainer = VBoxContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_theme_constant_override("separation", 0)
	_actions.add_child(holder)
	var image: TextureRect = icon if icon != null else _icon(icon_file)
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.add_child(image)
	_action_icons.append(image)
	var count: Label = _label("", 2.7, TEXT_COLOR)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	holder.add_child(count)
	_actions.add_child(_gap())
	return count


func _gap() -> Control:
	var gap: Control = Control.new()
	gap.name = "Gap%d" % _actions.get_child_count()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


func _label(text: String, size_units: float, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_fonts[label] = size_units
	return label


func _icon(file_name: String) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture = _load(ICON_DIR + file_name)
	return rect


func _shade(from: Color, to: Color) -> TextureRect:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, from)
	gradient.set_color(1, to)
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	texture.width = 4
	texture.height = 64
	var rect: TextureRect = TextureRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture = texture
	return rect


func _fill(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# --- Pictures, likes, avatar ---------------------------------------------------------------

## The post's picture, or a gradient in its colour if the file is missing.
func _post_texture(id: String) -> Texture2D:
	if _textures.has(id):
		return _textures[id]
	var texture: Texture2D = _load(ICON_DIR + "post_%s.svg" % id)
	if texture == null:
		var color: Color = PhoneFeed.COLORS.get(id, Color.GRAY)
		var gradient: Gradient = Gradient.new()
		gradient.set_color(0, color.lightened(0.15))
		gradient.set_color(1, color.darkened(0.7))
		var fallback: GradientTexture2D = GradientTexture2D.new()
		fallback.gradient = gradient
		fallback.fill_to = Vector2(0.3, 1.0)
		fallback.width = 36
		fallback.height = 64
		texture = fallback
	_textures[id] = texture
	return texture


func _load(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _refresh_like() -> void:
	var id: String = feed.current_id()
	heart_icon.self_modulate = LIKE_COLOR if feed.is_liked(id) else TEXT_COLOR
	like_label.text = PhoneFeed.format_count(feed.like_count(id))


func _style_avatar(color: Color) -> void:
	var style: StyleBoxFlat = _circle(color)
	style.set_border_width_all(_px(0.45))
	style.border_color = TEXT_COLOR
	_avatar.add_theme_stylebox_override("panel", style)


func _circle(color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(roundi(50.0 * _u))
	style.anti_aliasing = true
	return style


## A spinning record in the post's colour, like the music disc of a short-video app.
func _draw_disc() -> void:
	var radius: float = _disc.size.x * 0.5
	var center: Vector2 = _disc.size * 0.5
	var color: Color = PhoneFeed.COLORS.get(feed.current_id(), Color.GRAY) if feed != null else Color.GRAY
	_disc.draw_circle(center, radius, Color(0.08, 0.08, 0.1))
	for ring: float in [0.82, 0.66]:
		_disc.draw_arc(center, radius * ring, 0.0, TAU, 32, Color(1, 1, 1, 0.12), maxf(1.0, 0.2 * _u), true)
	_disc.draw_circle(center, radius * 0.42, color)
	var mark: Vector2 = center + Vector2.from_angle(_disc_angle) * radius * 0.26
	_disc.draw_circle(mark, radius * 0.08, Color(1, 1, 1, 0.85))
	_disc.draw_circle(center, radius * 0.1, Color(0.08, 0.08, 0.1))


func _px(units: float) -> int:
	return maxi(1, roundi(units * _u))
