class_name ScreenFlow
extends Node
## Tracks which screen of the mission is active and moves to the next one.
## Screens only report "finished"; this node decides what comes next.
## Steps map onto the existing GameState phases; they never replace them.
##
## It also owns the smartphone (Screen 11, #12): the automatic alert after the shaking stops,
## taking the phone out with phone_toggle while exploring, and the phone flashlight.
## It also runs Screen 12 (#13) right after the alert is closed: the view turns to the window, the
## red fire glow starts, then "It looks like there is a fire nearby..." appears (no announcement).
## The phone itself never reads GameState and never freezes the player; this node does both.

enum Step {
	MISSION1_INTRO,
	EXPLORE_PREP,
	## Screen 07 (#8): Preparation Score after the bag is packed. Not tied to a phase;
	## the bag can only be packed in PREP (it is read-only afterwards).
	## Screen 10 (#11): shown once after the earthquake stops (QUAKE -> MITIGATION).
	SAFETY_CHECK,
	## Screen 11 (#12): the earthquake alert on the smartphone. Shown in MITIGATION, about a
	## second after the player continues from Screen 10. The phase stays MITIGATION.
	PHONE_ALERT,
	## Screen 12 (#13): the view turns to the window, the glow starts, and the fire text shows.
	## Shown in MITIGATION after the player closes the phone alert. The phase stays MITIGATION.
	FIRE_ANNOUNCEMENT,
	## Screen 13 (#14): the Mission 2 briefing after the fire announcement. Continue opens
	## Screen 14 (#15), the evacuation exploration. The phase stays MITIGATION (no new phase).
	MISSION2_INTRO,
	## Screen 18 (#19): the elevator stopped with the player inside (Game Over). Continue opens
	## the final result. The phase stays as it was; the run has already ended.
	ELEVATOR_TRAP,
	## Screen 01 (#2): the title screen, the first step of a fresh start. Game Start resets the
	## run and opens Screen 03 (MISSION1_INTRO); the How to Play guide (Screen 02) opens over it.
	## Added last so the numbers of the other steps (saved in scenes) do not change.
	TITLE,
	## The player left the building with the gas or the breaker still on: the view turns up to
	## their burning apartment and the text hints at the cause (HomeFire). The phase stays.
	HOME_FIRE,
	## The clock runs backwards (TimeRewindScreen); the player is moved back into the room.
	TIME_REWIND,
	## The mission shown in the room after the time slip ("Prevent the Electrical Leak", or
	## "Get Out Without the Elevator" after the elevator).
	LEAK_MISSION,
	## After the preparation result: the player says they are sleepy (one line), then goes to bed
	## by themselves: put in front of the bed, the screen fades to black, they fall asleep and the
	## quake starts. The player is frozen meanwhile.
	SLEEPY,
	## The player took the elevator after the quake and it stopped between floors: the text says
	## why that was wrong, then the clock runs back (TIME_REWIND), as for the apartment fire.
	ELEVATOR_SLIP,
	## On the way home (PREP): the player calls the elevator on the ground floor (ElevatorController.called_to_floor)
	## and their friend's Chat App message arrives on the phone. The player is frozen while it is
	## read; closing the phone goes back to EXPLORE_PREP. Once per run. The phase stays PREP.
	FRIEND_MESSAGE,
	## Opening scene after Game Start: an old lady walks up to the player, jokes that an earthquake
	## might come, then walks away (OldLady + DialogueBox). The player is frozen. Then
	## MISSION1_INTRO. "Play Again" skips it. Added last so the other step numbers do not change.
	GRANDMA_INTRO,
	## Mission 2 is done when the player steps out of the building with the breaker, gas and bag
	## done (EVACUATION): Mission 3 (go to the shelter) opens in the middle of the screen. Once
	## per run; continuing goes back to exploring. The phase stays EVACUATION.
	MISSION3_INTRO,
	## Mission 1-2 (prepare for the earthquake): opens when the player has walked about a step into
	## the flat (HomeArrival.arrived, then MISSION12_STEP_DISTANCE). Once per run; continuing goes
	## back to exploring. The phase stays PREP.
	MISSION1_2_INTRO,
	## After Game Start, the first time in this browser session: the opaque loading screen is up
	## while the 3D world is drawn for the first time (WorldWarmup compiles the shaders in
	## chunks, the progress bar moves in between). Then GRANDMA_INTRO. Added last.
	LOADING,
}

signal step_changed(step: Step)
## The player pressed Next on the Preparation Score screen.
signal preparation_result_finished
## The player pressed Continue on the Safety Check screen. Screen 11 (smartphone alert) hooks in here.
signal safety_check_finished
## The fire text of Screen 12 ended. Screen 13 (Mission 2 intro) follows it.
signal fire_announcement_finished
## The player continued past the elevator-trap Game Over screen. The final result follows.
signal elevator_trap_finished
## The player chose Game Start on the title screen; the run has just been reset.
signal game_started

## Message text key per step (see ScreenTexts). Steps without an entry have no message screen.
const STEP_MESSAGE_KEYS: Dictionary = {
	Step.MISSION1_INTRO: &"mission1_intro",
	Step.MISSION1_2_INTRO: &"mission1_2_intro",
	Step.MISSION2_INTRO: &"mission2_intro",
	Step.MISSION3_INTRO: &"mission3_intro",
	Step.ELEVATOR_TRAP: &"elevator_trap",
	# SAFETY_CHECK has no fixed key: it shows the "well done" or the "hurt" text (see _message_key).
}

## The old lady's lines (GameText keys) and the speaker name shown on the tag.
const GRANDMA_NAME_KEY: String = "screen.grandma.name"
## Metres the player walks into the flat (from where they crossed the genkan) before Mission 1-2 opens.
const MISSION12_STEP_DISTANCE: float = 1.0
const GRANDMA_LINE_KEYS: Array[String] = [
	"screen.grandma.line_1",
	"screen.grandma.line_2",
	"screen.grandma.line_3",
]
## Metres: she appears this far to the player's right and a little ahead, walks to stand
## GRANDMA_STAND_DISTANCE in front of them, and afterwards leaves to the same side.
const GRANDMA_SIDE_DISTANCE: float = 7.0
## How far to the side she walks off before Mission 1-1 opens (shorter than the way in).
const GRANDMA_LEAVE_DISTANCE: float = 4.5
const GRANDMA_AHEAD_START: float = 2.0
const GRANDMA_STAND_DISTANCE: float = 1.8
## Seconds the view takes to turn towards her once she has arrived.
const GRANDMA_TURN_SECONDS: float = 0.7

const NEXT_STEP: Dictionary = {
	Step.MISSION1_INTRO: Step.EXPLORE_PREP,
}

## Screen 12: seconds the view takes to turn to the window, and the pause after the red glow
## starts (about its fade-in) before the text appears.
const FIRE_VIEW_SECONDS: float = 1.2
## The view turns round and up to the burning apartment (a longer turn, looking up steeply).
const HOME_FIRE_VIEW_SECONDS: float = 2.0
const HOME_FIRE_MAX_PITCH_DEG: float = 75.0
## Metres (on the ground) between the player and the burning room before the view turns up.
## Right outside the entrance the canopy and the roof edge hide the 6th floor.
const HOME_FIRE_DISTANCE: float = 16.0
## Past this distance the view turns up even if something hides the room.
const HOME_FIRE_FORCE_DISTANCE: float = 40.0
## Seconds between the elevator stopping and its text.
const ELEVATOR_TEXT_DELAY: float = 1.0
## GameText keys of the elevator time slip, shown one after another at the bottom.
const ELEVATOR_LINE_KEYS: Array[String] = ["screen.elevator_slip"]
## GameText keys of the player's sleepy words after the preparation (Mission 1).
const SLEEPY_LINE_KEYS: Array[String] = ["screen.sleepy"]
const FIRE_TEXT_DELAY: float = 1.5

## Seconds between continuing from Screen 10 and the phone alert.
const PHONE_ALERT_DELAY: float = 1.0
## Seconds from calling the elevator on 1F until the friend's Chat App message arrives.
const FRIEND_MESSAGE_DELAY: float = 1.0
## Debug jumps (debug builds only: the editor and `godot --path .`, never the exported release
## build). Each key opens one screen from free exploration. F5 (force the quake) is in
## QuakeController. Keep this table, docs/GODOT_RULES.md and README.md in step.
const DEBUG_KEY_STEPS: Dictionary = {
	KEY_F6: Step.MISSION1_INTRO,
	KEY_F7: Step.MISSION2_INTRO,
	KEY_F4: Step.FRIEND_MESSAGE,
	KEY_F9: Step.PHONE_ALERT,
	KEY_F10: Step.FIRE_ANNOUNCEMENT,
}

@export var player: CharacterBody3D
## Where to begin. Change it to test later screens when running the apartment scene directly (F6).
@export var start_step: Step = Step.TITLE

## Set by skip_title_on_next_load() ("Play Again"): the next ScreenFlow to start goes straight
## to Screen 03 instead of the title. Static, so it survives reload_current_scene().
static var _skip_title_once: bool = false
## True once the world has been drawn (shaders compiled): a scene reload (Play Again, Return to
## Title) does not need the loading screen again. Static, so it survives reload_current_scene().
static var _world_warmed: bool = false
## The untested chunked warm-up (WorldWarmup) instead of drawing the world once.
const USE_CHUNKED_WARMUP: bool = false

@onready var message_screen: MessageScreen = %MessageScreen
@onready var smartphone: Smartphone = %Smartphone
@onready var fire_announcement_screen: FireAnnouncementScreen = %FireAnnouncementScreen
@onready var title_screen: TitleScreen = %TitleScreen
@onready var loading_screen: LoadingScreen = %LoadingScreen
@onready var time_rewind_screen: TimeRewindScreen = %TimeRewindScreen
@onready var dialogue_box: DialogueBox = %DialogueBox

var current_step: Step = Step.MISSION1_INTRO
var _last_phase: GameState.Phase = GameState.Phase.PREP
var _safety_check_shown: bool = false
## True from continuing past Screen 10 until the alert is shown.
var _alert_pending: bool = false
var _fire_tween: Tween = null
## What burns the apartment in the current time slip (HomeFire.Cause).
var _home_fire_cause: HomeFire.Cause = HomeFire.Cause.NONE
## True from stepping out with the gas or the breaker on until the player is far enough away to
## see the burning room (HOME_FIRE_DISTANCE).
var _home_fire_armed: bool = false
## True when the current time slip comes from the elevator, not from the apartment fire.
var _slip_by_elevator: bool = false
## True from the moment the player sees the fire (or the elevator stops) until they continue the
## mission after the time slip: no second slip may start meanwhile. It must be cleared when the
## mission is continued, or the next evacuation would show no fire.
var _slip_running: bool = false
var _alert_delay_left: float = 0.0
## True while the phone is out in free mode (taken out with phone_toggle).
var _free_phone_out: bool = false
## The friend's message: true from calling the elevator on 1F until it is shown, and once shown
## (it comes once per run).
var _friend_message_pending: bool = false
## Counts down FRIEND_MESSAGE_DELAY after the call; the message waits for it.
var _friend_message_delay_left: float = 0.0
## True while a mission screen opened with [M] is up (see review_mission()).
var _reviewing_mission: bool = false
var _friend_message_shown: bool = false
## The old lady of the opening scene while it runs (null otherwise).
var _grandma: OldLady = null
## Mission 3's screen: true from stepping out (EVACUATION) until it is shown; once per run.
var _mission3_pending: bool = false
## True while the townspeople are held still (see crowd_should_hold()).
var _crowd_held: bool = false
## Plays the sound effects (created in _ready, see SoundDirector).
var _sounds: SoundDirector = null
## True from continuing the mission after a time slip until the player steps out again: the gas
## door, the valve and the breaker that are still on glow red now and then (LeakHintRules).
var _leak_hint_on: bool = false
var _leak_hint_clock: float = 0.0
var _mission3_shown: bool = false
## Mission 1-2's screen: waits from arriving home until the player has walked a step in.
var _mission12_pending: bool = false
var _mission12_shown: bool = false
var _mission12_origin: Vector3 = Vector3.ZERO
## How long this run has taken (Screen 20 shows it). Started by a new run, stopped by
## show_final_result_backdrop(); not kept in GameState.
var run_clock: RunClock = RunClock.new()
## Time from the start of the quake until the shelter: the time score (Scoring). Started the first
## time the phase becomes QUAKE, stopped with the run clock, cleared by a new run (PREP). Time
## slips are part of it. Not kept in GameState.
var quake_clock: RunClock = RunClock.new()
var _quake_clock_started: bool = false


func _ready() -> void:
	message_screen.continued.connect(_on_message_continued)
	_sounds = SoundDirector.new()
	_sounds.player = player
	_sounds.title_open = Callable(self, &"_is_title_open")
	add_child(_sounds)
	smartphone.alert_closed.connect(_on_phone_alert_closed)
	smartphone.message_closed.connect(_on_phone_message_closed)
	smartphone.phone_closed.connect(_on_phone_closed)
	smartphone.flashlight_toggled.connect(_on_flashlight_toggled)
	fire_announcement_screen.finished.connect(_on_fire_announcement_finished)
	time_rewind_screen.black_reached.connect(_on_time_slip_black)
	time_rewind_screen.finished.connect(_on_time_rewind_finished)
	dialogue_box.finished.connect(_on_grandma_talk_finished)
	_connect_town.call_deferred()
	title_screen.start_pressed.connect(_on_title_start_pressed)
	_last_phase = GameState.current_phase
	GameState.phase_changed.connect(_on_phase_changed)
	# The root viewport outlives a scene reload, so start with the 3D view on.
	_set_world_rendering(true)
	var step: Step = first_step(start_step)
	# Play Again (or a scene set to start past the title) begins a run right away.
	if step != Step.TITLE:
		run_clock.start()
	go_to(step)


## "Play Again" on the final result: call before reloading the scene so the new run skips the
## title and starts at Screen 03. "Return to Title" just reloads.
static func skip_title_on_next_load() -> void:
	_skip_title_once = true


## The step a freshly loaded ScreenFlow starts at. Uses up a pending skip_title_on_next_load().
static func first_step(configured: Step) -> Step:
	var skip: bool = _skip_title_once
	_skip_title_once = false
	if skip and configured == Step.TITLE:
		return Step.MISSION1_INTRO
	return configured


func go_to(step: Step) -> void:
	current_step = step
	step_changed.emit(step)
	if step == Step.TITLE:
		_show_title()
		return
	if step == Step.LOADING:
		_run_loading()
		return
	if step == Step.PHONE_ALERT:
		_show_phone_alert()
		return
	if step == Step.FRIEND_MESSAGE:
		_show_friend_message()
		return
	if step == Step.FIRE_ANNOUNCEMENT:
		_show_fire_announcement()
		return
	if step == Step.GRANDMA_INTRO:
		_start_grandma_intro()
		return
	if step == Step.HOME_FIRE:
		_slip_running = true
		_set_slip_by_elevator(false)
		_sounds.set_fire(true)
		_show_home_fire()
		return
	if step == Step.ELEVATOR_SLIP:
		_slip_running = true
		_set_slip_by_elevator(true)
		_show_elevator_slip()
		return
	if step == Step.SLEEPY:
		_put_phone_away()
		_freeze_player(true)
		fire_announcement_screen.start(SLEEPY_LINE_KEYS)
		return
	if step == Step.TIME_REWIND:
		_put_phone_away()
		_freeze_player(true)
		_sounds.play_rewind()
		time_rewind_screen.start()
		return
	var key: StringName = _message_key(step)
	if key != &"" and ScreenTexts.has_message(key):
		_put_phone_away()
		_freeze_player(true)
		message_screen.show_message(ScreenTexts.get_title(key), ScreenTexts.get_marked_body(key),
				ScreenTexts.get_prompt_key(key), ScreenTexts.get_style(key))
		return
	_enter_gameplay_step(step)


## Screen 10 depends on how the quake went: avoided (took cover) or not.
## Until the desk exists, "took cover" means the player crouched in the cover zone.
func _message_key(step: Step) -> StringName:
	if step == Step.SAFETY_CHECK:
		return &"quake_avoided" if GameState.took_cover_in_quake else &"quake_hit"
	if step == Step.LEAK_MISSION:
		return &"mission_no_elevator" if _slip_by_elevator else HomeFire.mission_key(_home_fire_cause)
	return STEP_MESSAGE_KEYS.get(step, &"")


## True when the last time slip was the elevator one (not the apartment fire).
func last_slip_by_elevator() -> bool:
	return _slip_by_elevator


## Remembers which time slip ran last and tells the Profile overlay (group "profile_screen").
func _set_slip_by_elevator(value: bool) -> void:
	_slip_by_elevator = value
	get_tree().call_group(ProfileScreen.GROUP, &"set_elevator_slip", value)


func _is_title_open() -> bool:
	return title_screen.visible


func _enter_gameplay_step(step: Step) -> void:
	if step == Step.EXPLORE_PREP:
		GameState.set_phase(GameState.Phase.PREP)
	_resume_player()


# --- Title screen (Screen 01, #2) -----------------------------------------------------------


func _show_title() -> void:
	_alert_pending = false
	_put_phone_away()
	_freeze_player(true)
	# The buttons take mouse clicks.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	title_screen.open()
	# The title backdrop is opaque: skip drawing the 3D world behind it (WebGL draw calls).
	_set_world_rendering(false)


## Turns rendering of the 3D world on or off. Off only while a fully opaque screen covers it:
## the title and the final result.
func _set_world_rendering(on: bool) -> void:
	get_viewport().disable_3d = not on


## Call when the final result (Screen 20) opens: its backdrop is effectively opaque, so the 3D
## world is not drawn behind it. It comes back on when the scene reloads (Play Again, Return to
## Title): _ready() turns it on.
func show_final_result_backdrop() -> void:
	run_clock.stop()
	quake_clock.stop()
	_set_world_rendering(false)


## Seconds the run has taken so far (the final time once the result is open).
func run_seconds() -> float:
	return run_clock.elapsed_seconds()


## Seconds from the start of the quake until now (the final time once the result is open);
## negative when the quake never started (no time points).
func quake_seconds() -> float:
	return quake_clock.elapsed_seconds() if _quake_clock_started else -1.0


## Game Start: a new run from a clean state, then Screen 03 (Mission 1 introduction).
func _on_title_start_pressed() -> void:
	if current_step != Step.TITLE:
		return
	title_screen.close()
	GameState.reset_run()
	run_clock.start()
	game_started.emit()
	# The click or key press is a user gesture, so the browser allows Pointer Lock here.
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _world_warmed:
		_set_world_rendering(true)
		go_to(Step.GRANDMA_INTRO)
	else:
		go_to(Step.LOADING)


## The loading screen goes up first and is drawn (two frames) before anything heavy runs, so the
## player sees that the game did not crash. Then the world is drawn piece by piece behind it.
func _run_loading() -> void:
	_freeze_player(true)
	loading_screen.open()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_set_world_rendering(true)
	if USE_CHUNKED_WARMUP and is_instance_valid(player) and player.get_parent() is Node3D:
		var warmup: WorldWarmup = WorldWarmup.new()
		warmup.progress.connect(loading_screen.set_progress)
		await warmup.run(get_tree(), player.get_parent() as Node3D)
	else:
		# Basic: the first 3D frames (the shader compiles) happen behind the loading screen.
		for i: int in 4:
			await RenderingServer.frame_post_draw
			loading_screen.set_progress(float(i + 1) / 4.0)
	_world_warmed = true
	loading_screen.close()
	go_to(Step.GRANDMA_INTRO)


## Call when the elevator has trapped the player (Screen 18). The run must already be ended.
func show_elevator_trap() -> void:
	go_to(Step.ELEVATOR_TRAP)


## Call when the elevator stopped with the player inside after the quake: instead of a Game Over
## the player is told why that was wrong and goes back in time (Step.ELEVATOR_SLIP).
func show_elevator_slip() -> void:
	if _slip_running:
		return
	go_to(Step.ELEVATOR_SLIP)


## Call when the bag packing screen closes (Screen 06). The Preparation Score is no longer shown
## here: it is only part of the final result (Screen 20). The player feels sleepy and goes to bed
## by themselves (sleeping starts the quake); the player stays frozen until then.
func show_preparation_result() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	preparation_result_finished.emit()
	if GameState.current_phase == GameState.Phase.PREP:
		go_to(Step.SLEEPY)
	else:
		_resume_player()


## [M]: the player reads the mission screen again. Only while exploring (no screen, overlay or
## phone in the way); the flow does not move on, continuing just gives control back.
func can_review_mission() -> bool:
	return _player_is_exploring() and not smartphone.is_open() and not _alert_pending \
			and not _friend_message_pending


## True when the mission screen can open straight from a Profile / Bag / Guide overlay: the
## player is already frozen by the overlay, so only a free, normal moment counts (no message
## screen up, not the title, not the quake).
func can_review_from_overlay(key: StringName) -> bool:
	return ScreenTexts.has_message(key) and not message_screen.visible and not title_screen.visible \
			and GameState.current_phase != GameState.Phase.QUAKE


## from_overlay: opened from an overlay with [M] (the overlay has just closed and the player
## stays frozen). Otherwise the player must be exploring.
func review_mission(key: StringName, from_overlay: bool = false) -> void:
	if from_overlay:
		if not can_review_from_overlay(key):
			return
	elif not can_review_mission() or not ScreenTexts.has_message(key):
		return
	_reviewing_mission = true
	_put_phone_away()
	_freeze_player(true)
	# The usual "[E] Continue" even for Mission 2 ("Start"): nothing starts, the player just goes on.
	message_screen.show_message(ScreenTexts.get_title(key), ScreenTexts.get_marked_body(key),
			"screen.continue_prompt", ScreenTexts.get_style(key))


func is_reviewing_mission() -> bool:
	return _reviewing_mission and message_screen.visible


## The player jumps from the re-read mission screen straight to an overlay ([P] / [B] / [G]):
## the screen closes but the player stays frozen (the overlay takes over). Only the screen opened
## with [M]; the mission screens of the flow (Game Start, Mission 2 and 3, after a time slip) never
## switch. Returns true when it was the re-read screen.
func leave_mission_review() -> bool:
	if not is_reviewing_mission():
		return false
	message_screen.close()
	_reviewing_mission = false
	return true


## [M] again closes the mission screen, like [E].
func close_mission_review() -> void:
	if not is_reviewing_mission():
		return
	message_screen.close()
	_on_message_continued()


func _on_message_continued() -> void:
	if _reviewing_mission:
		_reviewing_mission = false
		_resume_player()
		return
	if current_step == Step.SAFETY_CHECK:
		safety_check_finished.emit()
		_resume_player()
		# Screen 11: the phone alert arrives about a second later.
		_alert_pending = true
		_alert_delay_left = PHONE_ALERT_DELAY
		return
	if current_step == Step.ELEVATOR_TRAP:
		# Game Over is terminal: the player stays frozen and goes on to the result screen.
		elevator_trap_finished.emit()
		return
	if current_step == Step.LEAK_MISSION:
		# The time slip is over: the next time the player steps out it can start again.
		_slip_running = false
		_leak_hint_on = true
		_leak_hint_clock = LeakHintRules.PERIOD - LeakHintRules.FIRST_DELAY
	if NEXT_STEP.has(current_step):
		go_to(NEXT_STEP[current_step])
	else:
		_resume_player()


# --- Opening scene: the old lady ---------------------------------------------------------------


## The player is frozen; the old lady walks up from the right, the view turns to her, she talks
## (DialogueBox), walks off to the right, and then Screen 03 opens.
func _start_grandma_intro() -> void:
	_put_phone_away()
	_freeze_player(true)
	_free_grandma()
	if not is_instance_valid(player):
		go_to(Step.MISSION1_INTRO)
		return
	var flat_forward: Vector3 = -player.global_transform.basis.z
	flat_forward.y = 0.0
	flat_forward = flat_forward.normalized()
	var right: Vector3 = flat_forward.cross(Vector3.UP).normalized()
	var base: Vector3 = player.global_position
	var side: Vector3 = right * GRANDMA_SIDE_DISTANCE
	_grandma = preload("res://scenes/props/old_lady.tscn").instantiate() as OldLady
	player.get_parent().add_child(_grandma)
	var world: Node3D = _grandma.get_parent() as Node3D
	_grandma.position = world.to_local(base + side + flat_forward * GRANDMA_AHEAD_START)
	var stand: Vector3 = base + flat_forward * GRANDMA_STAND_DISTANCE
	_grandma.arrived.connect(_on_grandma_arrived)
	_grandma.left.connect(_on_grandma_left)
	_grandma.approach(world.to_local(stand), world.to_local(base))


func _on_grandma_arrived() -> void:
	if current_step != Step.GRANDMA_INTRO or not is_instance_valid(player):
		return
	var head: Node3D = player.get_node("Head") as Node3D
	var angles: Vector2 = _look_angles(_grandma.global_position + Vector3(0.0, 1.5, 0.0), 20.0)
	_kill_fire_tween()
	_fire_tween = create_tween()
	_fire_tween.tween_method(_turn_view.bind(player.rotation.y, head.rotation.x, angles),
			0.0, 1.0, GRANDMA_TURN_SECONDS)
	_fire_tween.finished.connect(_on_grandma_view_turned)


func _on_grandma_view_turned() -> void:
	if current_step == Step.GRANDMA_INTRO:
		dialogue_box.show_lines(GRANDMA_NAME_KEY, GRANDMA_LINE_KEYS)


func _on_grandma_talk_finished() -> void:
	if current_step != Step.GRANDMA_INTRO or _grandma == null:
		return
	var forward: Vector3 = -player.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right: Vector3 = forward.cross(Vector3.UP).normalized()
	var world: Node3D = _grandma.get_parent() as Node3D
	_grandma.leave(world.to_local(player.global_position + right * GRANDMA_LEAVE_DISTANCE + forward * GRANDMA_AHEAD_START))


func _on_grandma_left() -> void:
	if current_step != Step.GRANDMA_INTRO:
		return
	_free_grandma()
	go_to(Step.MISSION1_INTRO)


func _free_grandma() -> void:
	if is_instance_valid(_grandma):
		_grandma.queue_free()
	_grandma = null


# --- Smartphone (Screen 11, #12) -------------------------------------------------------------


func _process(delta: float) -> void:
	run_clock.advance(delta)
	quake_clock.advance(delta)
	_update_crowd_hold()
	_update_leak_hint(delta)
	# The free-mode phone is only out while the player explores: an overlay, the bag UI, a
	# message screen, the debrief (they all freeze the player) or a new quake put it away.
	if _free_phone_out and not _player_is_exploring():
		_put_phone_away()
	# The Map app shows where the player is (the phone never reads the player itself).
	if smartphone.is_open() and is_instance_valid(player):
		smartphone.set_map_pose(player.global_position, -player.global_transform.basis.z)
	if _home_fire_armed and _player_is_exploring() and _far_enough_to_see_home_fire():
		_home_fire_armed = false
		_start_home_fire_if_needed()
	# Mission 3 waits the same way (no other screen, no phone) and opens once.
	if _mission3_pending and _player_is_exploring() and not smartphone.visible \
			and not _alert_pending:
		_mission3_pending = false
		_mission3_shown = true
		go_to(Step.MISSION3_INTRO)
	# Mission 1-2 opens once the player has walked a step into the flat (and nothing else is open).
	if _mission12_pending and _player_is_exploring() and not smartphone.visible and not _alert_pending \
			and is_instance_valid(player):
		var moved: Vector3 = player.global_position - _mission12_origin
		if Vector2(moved.x, moved.z).length() >= MISSION12_STEP_DISTANCE:
			_mission12_pending = false
			_mission12_shown = true
			go_to(Step.MISSION1_2_INTRO)
	# The friend's message waits until the player explores and the phone is fully put away.
	if _friend_message_pending:
		_friend_message_delay_left -= delta
	if _friend_message_pending and _friend_message_delay_left <= 0.0 and _player_is_exploring() \
			and not smartphone.visible and not _alert_pending:
		go_to(Step.FRIEND_MESSAGE)
	if _alert_pending:
		_alert_delay_left -= delta
		# Wait for the delay, and until no other screen is open, so the alert never stacks on one.
		if _alert_delay_left <= 0.0 and _player_is_exploring():
			go_to(Step.PHONE_ALERT)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.echo:
		return
	if OS.is_debug_build() and event is InputEventKey and event.pressed:
		var jump: int = _debug_step_for(event)
		if jump >= 0:
			if _player_is_exploring() and not smartphone.is_open():
				get_viewport().set_input_as_handled()
				_debug_jump_to(jump as Step)
			return
	# The Smartphone is our child, so while it is open it gets (and handles) the key first.
	if event.is_action_pressed(&"phone_toggle") and _can_open_phone():
		# Handled, so the same Up press does not also move the phone's selection.
		get_viewport().set_input_as_handled()
		_free_phone_out = true
		smartphone.open_phone()
		return
	# [F] switches the phone light on and off. A held item that has its own [F] use
	# (first aid kit, mobile battery) handles the key first.
	if event.is_action_pressed(&"item_use") and _player_is_exploring() and not smartphone.is_open():
		get_viewport().set_input_as_handled()
		smartphone.toggle_flashlight_quick()


## The Step a debug key jumps to, or -1 when the key is not a debug key.
func _debug_step_for(event: InputEventKey) -> int:
	for key: Key in DEBUG_KEY_STEPS:
		if event.keycode == key or event.physical_keycode == key:
			return DEBUG_KEY_STEPS[key] as int
	return -1


## Jump to a screen as if the run had got there. The later screens (phone alert, fire, Mission 2)
## belong to MITIGATION, so a jump from PREP moves the phase on; Mission 1 starts over: no pending
## alert, no fire effects, and continuing it puts the phase back to PREP.
func _debug_jump_to(step: Step) -> void:
	if step == Step.FRIEND_MESSAGE:
		# Stays in the phase it is in (normally PREP).
		go_to(step)
		return
	if step == Step.MISSION1_INTRO:
		_alert_pending = false
		_kill_fire_tween()
		get_tree().call_group(FireGlow.GROUP, &"stop")
		get_tree().call_group(FireFlames.HOME_GROUP, &"stop")
	elif GameState.current_phase == GameState.Phase.PREP:
		GameState.set_phase(GameState.Phase.MITIGATION)
	go_to(step)


## Free mode: Up takes the phone out while exploring. Same rule as ExplorationUI's
## _can_open_overlay (can_move is false while an overlay, the bag UI, a message screen,
## the Preparation Score or the debrief is up), plus no phone already out or alert on its way.
func _can_open_phone() -> bool:
	return _player_is_exploring() and not _alert_pending and not _friend_message_pending \
			and not smartphone.is_open()


func _player_is_exploring() -> bool:
	if not is_instance_valid(player) or not player.can_move:
		return false
	if message_screen.visible or fire_announcement_screen.visible \
			or title_screen.visible or time_rewind_screen.visible or dialogue_box.visible:
		return false
	var phase: GameState.Phase = GameState.current_phase
	return phase != GameState.Phase.QUAKE


func _on_phase_changed(new_phase: GameState.Phase) -> void:
	var old_phase: GameState.Phase = _last_phase
	_last_phase = new_phase
	if new_phase == GameState.Phase.QUAKE and not _quake_clock_started:
		_quake_clock_started = true
		quake_clock.start()
	elif new_phase == GameState.Phase.PREP:
		_quake_clock_started = false
		quake_clock.stop()
	if old_phase == GameState.Phase.QUAKE and new_phase == GameState.Phase.MITIGATION \
			and not _safety_check_shown:
		# The shaking has stopped: Screen 10 first (only once); Screen 11 follows it.
		_safety_check_shown = true
		go_to(Step.SAFETY_CHECK)
	elif new_phase == GameState.Phase.PREP:
		# reset_run(): a new run must not inherit a pending alert or the fire glow.
		_alert_pending = false
		_friend_message_pending = false
		_friend_message_shown = false
		_mission3_pending = false
		_mission3_shown = false
		_mission12_pending = false
		_mission12_shown = false
		_kill_fire_tween()
		get_tree().call_group(FireGlow.GROUP, &"stop")
		get_tree().call_group(FireFlames.HOME_GROUP, &"stop")
		time_rewind_screen.stop()
		_sounds.set_fire(false)
		_stop_leak_hint()
		_home_fire_cause = HomeFire.Cause.NONE
		_home_fire_armed = false
		_set_slip_by_elevator(false)
		_slip_running = false
	if new_phase == GameState.Phase.QUAKE and current_step == Step.SLEEPY:
		# The quake starts: the sleepy line is over.
		fire_announcement_screen.stop()


func _show_phone_alert() -> void:
	_alert_pending = false
	_free_phone_out = false
	# The phone has no mouse input, so the mouse stays captured.
	_freeze_player(true)
	smartphone.show_alert()


## The player called the elevator on a floor; on 1F the friend's message comes once per run, on the way home.
func _on_elevator_called(floor_num: int) -> void:
	if floor_num != 1:
		return
	if _friend_message_shown or _friend_message_pending or title_screen.visible:
		return
	if GameState.current_phase != GameState.Phase.PREP:
		return
	_friend_message_pending = true
	_friend_message_delay_left = FRIEND_MESSAGE_DELAY
	# A free-mode phone slides away first; the message follows once it is gone.
	_put_phone_away()


func _show_friend_message() -> void:
	_friend_message_pending = false
	_friend_message_shown = true
	_free_phone_out = false
	# The phone has no mouse input, so the mouse stays captured.
	_freeze_player(true)
	smartphone.show_message()


func _on_phone_message_closed() -> void:
	current_step = Step.EXPLORE_PREP
	step_changed.emit(current_step)
	_resume_player()


func _on_phone_alert_closed() -> void:
	# Screen 12 follows at once; the player stays frozen until it ends.
	go_to(Step.FIRE_ANNOUNCEMENT)


# --- Nearby-fire announcement (Screen 12, #13) -----------------------------------------------


func _show_fire_announcement() -> void:
	_put_phone_away()
	_freeze_player(true)
	# 1) the fire starts and the view turns to the window, so the house is already burning
	# when the view gets there, 2) the text appears.
	_kill_fire_tween()
	_start_fire_glow()
	var start_yaw: float = player.rotation.y
	var start_pitch: float = (player.get_node("Head") as Node3D).rotation.x
	var target: Vector2 = _window_view_angles()
	_fire_tween = create_tween()
	_fire_tween.tween_method(_turn_view.bind(start_yaw, start_pitch, target),
			0.0, 1.0, FIRE_VIEW_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fire_tween.tween_interval(FIRE_TEXT_DELAY)
	_fire_tween.tween_callback(fire_announcement_screen.start)


## Yaw (x) and head pitch (y), in radians, that look at the fire (the first `fire_glow` node:
## the burning house's flames, else the glow's look target) beyond the window.
## Without a glow node, or without a player, the view stays where it is.
func _window_view_angles() -> Vector2:
	var head: Node3D = player.get_node("Head") as Node3D
	var fire: Node3D = null
	for node: Node in get_tree().get_nodes_in_group(FireGlow.GROUP):
		if node is Node3D and node.has_method(&"look_point"):
			fire = node as Node3D
			break
	if fire == null:
		return Vector2(player.rotation.y, head.rotation.x)
	var aim: Vector3 = fire.call(&"look_point")
	# From a spot where the line to the fire hits the wall (the desk side), look at the window.
	for node: Node in get_tree().get_nodes_in_group(FireGlow.GROUP):
		if node.has_method(&"aim_point"):
			aim = node.call(&"aim_point", head.global_position, aim)
			break
	return _look_angles(aim, 30.0)


## Yaw (x) and head pitch (y), in radians, to look at `point`; the pitch is limited to
## +-`max_pitch_deg`. The player faces -Z at yaw 0.
func _look_angles(point: Vector3, max_pitch_deg: float) -> Vector2:
	var head: Node3D = player.get_node("Head") as Node3D
	var dir: Vector3 = point - head.global_position
	var flat: float = Vector2(dir.x, dir.z).length()
	var limit: float = deg_to_rad(max_pitch_deg)
	return Vector2(atan2(-dir.x, -dir.z), clampf(atan2(dir.y, flat), -limit, limit))


# --- The player's own apartment burns (time slip) ---------------------------------------------


## Finds the town's street trigger (it sits in the neighbourhood scene, which loads after us).
## The player walked into the flat's hallway: Mission 1-2 follows after a step (once per run).
func _on_home_arrived() -> void:
	if _mission12_shown or GameState.current_phase != GameState.Phase.PREP or not is_instance_valid(player):
		return
	_mission12_pending = true
	_mission12_origin = player.global_position


func _connect_town() -> void:
	var arrival: HomeArrival = get_tree().get_first_node_in_group(HomeArrival.GROUP) as HomeArrival
	if arrival != null and not arrival.arrived.is_connected(_on_home_arrived):
		arrival.arrived.connect(_on_home_arrived)
	var town: Node = get_tree().get_first_node_in_group(TownEvacuation.GROUP)
	if town != null and not town.is_connected(&"player_stepped_out", _on_player_stepped_out):
		town.connect(&"player_stepped_out", _on_player_stepped_out)
	var entrance: EntranceExitTrigger = get_tree().get_first_node_in_group(EntranceExitTrigger.GROUP) \
			as EntranceExitTrigger
	if entrance != null and not entrance.player_exited.is_connected(_on_entrance_exited):
		entrance.player_exited.connect(_on_entrance_exited)
	# The elevator's 1F call sends the friend's Chat App message.
	var elevator: ElevatorController = get_tree().get_first_node_in_group(ElevatorController.GROUP) \
			as ElevatorController
	if elevator != null and not elevator.called_to_floor.is_connected(_on_elevator_called):
		elevator.called_to_floor.connect(_on_elevator_called)


## Glows the door, valve or breaker that is still on, every LeakHintRules.PERIOD seconds while the
## player explores. It ends once nothing is left on or the player has stepped out.
func _update_leak_hint(delta: float) -> void:
	if not _leak_hint_on or not _player_is_exploring():
		return
	_leak_hint_clock += delta
	if _leak_hint_clock < LeakHintRules.PERIOD:
		return
	_leak_hint_clock = 0.0
	var pulses: Array = get_tree().get_nodes_in_group(HintPulse.GROUP)
	var door_open: bool = false
	for node: Node in pulses:
		var hint: HintPulse = node as HintPulse
		if hint.hint_id == LeakHintRules.TARGET_DOOR:
			door_open = hint.door_is_open()
	var ids: Array[StringName] = LeakHintRules.targets(GameState.time_slips,
			GameState.gas_shut_off, GameState.breaker_shut_off, door_open)
	if ids.is_empty():
		_stop_leak_hint()
		return
	for node: Node in pulses:
		var hint: HintPulse = node as HintPulse
		if ids.has(hint.hint_id):
			hint.pulse()


func _stop_leak_hint() -> void:
	_leak_hint_on = false
	for node: Node in get_tree().get_nodes_in_group(HintPulse.GROUP):
		(node as HintPulse).stop()


## The player stepped out of the building after the quake. With the gas or the breaker still on
## their own apartment is burning: once they are far enough away to see the 6th floor, the view
## turns up to it (Step.HOME_FIRE).
## The player walked out of the entrance. With the breaker, gas and bag done (EVACUATION) Mission 2
## is complete and Mission 3 opens; with the gas or the breaker still on (MITIGATION) nothing opens
## (the time slip follows, see _on_player_stepped_out).
func _on_entrance_exited() -> void:
	if title_screen.visible or _slip_running or _mission3_shown:
		return
	if GameState.current_phase == GameState.Phase.EVACUATION:
		_mission3_pending = true


func _on_player_stepped_out() -> void:
	if _slip_running or title_screen.visible:
		return
	_stop_leak_hint()
	if HomeFire.cause_for(GameState.gas_shut_off, GameState.breaker_shut_off) != HomeFire.Cause.NONE:
		_home_fire_armed = true


## True when the player is HOME_FIRE_DISTANCE or more from the burning room and nothing (a
## house, a pole, the canopy) stands between their eyes and it. Far away (HOME_FIRE_FORCE_DISTANCE)
## it starts anyway, so the player cannot walk past it.
func _far_enough_to_see_home_fire() -> bool:
	var fire: Node3D = get_tree().get_first_node_in_group(FireFlames.HOME_GROUP) as Node3D
	if fire == null or not is_instance_valid(player):
		return false
	var offset: Vector3 = player.global_position - fire.global_position
	var flat: float = Vector2(offset.x, offset.z).length()
	if flat < HOME_FIRE_DISTANCE:
		return false
	if flat >= HOME_FIRE_FORCE_DISTANCE:
		return true
	var eye: Vector3 = (player.get_node("Head") as Node3D).global_position
	# Stop short of the flames: they sit on the building, whose own walls must not count.
	var to_fire: Vector3 = fire.global_position + Vector3.UP - eye
	var query := PhysicsRayQueryParameters3D.create(eye, eye + to_fire * (1.0 - 2.5 / to_fire.length()), 1)
	query.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _start_home_fire_if_needed() -> void:
	var cause: HomeFire.Cause = HomeFire.cause_for(GameState.gas_shut_off, GameState.breaker_shut_off)
	if cause == HomeFire.Cause.NONE:
		return
	_home_fire_cause = cause
	go_to(Step.HOME_FIRE)


func _show_home_fire() -> void:
	_put_phone_away()
	_freeze_player(true)
	_kill_fire_tween()
	var start_yaw: float = player.rotation.y
	var start_pitch: float = (player.get_node("Head") as Node3D).rotation.x
	var target: Vector2 = Vector2(start_yaw, start_pitch)
	for node: Node in get_tree().get_nodes_in_group(FireFlames.HOME_GROUP):
		if node.has_method(&"look_point"):
			target = _look_angles(node.call(&"look_point"), HOME_FIRE_MAX_PITCH_DEG)
			break
	# The flames start first (out of sight), so the apartment is already burning when the view
	# has turned round and up to it; then the text.
	_start_home_fire()
	_fire_tween = create_tween()
	_fire_tween.tween_method(_turn_view.bind(start_yaw, start_pitch, target),
			0.0, 1.0, HOME_FIRE_VIEW_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fire_tween.tween_interval(FIRE_TEXT_DELAY)
	_fire_tween.tween_callback(_show_home_fire_text)


func _start_home_fire() -> void:
	get_tree().call_group(FireFlames.HOME_GROUP, &"start")


## The sleepy line is over: the player goes to bed by themselves.
func _go_to_bed() -> void:
	var bed: Node = get_tree().get_first_node_in_group(&"bed")
	if bed != null and is_instance_valid(player) and bed.has_method(&"sleep_automatically"):
		bed.call(&"sleep_automatically", player)
	else:
		_resume_player()


## The cab has stopped (the elevator has already darkened and shaken): a moment of silence, then
## the text about the elevator, then the clock runs back.
func _show_elevator_slip() -> void:
	_put_phone_away()
	_freeze_player(true)
	_kill_fire_tween()
	_fire_tween = create_tween()
	_fire_tween.tween_interval(ELEVATOR_TEXT_DELAY)
	_fire_tween.tween_callback(fire_announcement_screen.start.bind(ELEVATOR_LINE_KEYS))


func _show_home_fire_text() -> void:
	fire_announcement_screen.start(HomeFire.notice_keys(_home_fire_cause))


## The screen is black: take the player back to the room after the quake. Everything the player
## did stays (GameState.rewind_to_mitigation); only the way out is undone.
func _on_time_slip_black() -> void:
	get_tree().call_group(FireFlames.HOME_GROUP, &"stop")
	# The elevator is as it was before the player got in (back on the 6th floor, doors shut).
	get_tree().call_group(ElevatorController.GROUP, &"reset_after_time_slip")
	# The way down the stairs is open again (the descent was finished before the slip).
	get_tree().call_group(EmergencyStairs.GROUP, &"reset_after_time_slip")
	GameState.rewind_to_mitigation(_slip_by_elevator)
	# The townspeople start over (walking their loops) and run again once the player next
	# reaches the ground floor. After the rewind: it can change the phase (back to
	# MITIGATION, and on to EVACUATION when everything is done) while the player still
	# stands in the town, which must not start the crowd again at once.
	get_tree().call_group(TownEvacuation.GROUP, &"reset_after_time_slip")
	_alert_pending = false
	_home_fire_armed = false
	# The entrance door shuts again, so the player has to open it to leave once more.
	get_tree().call_group(ExitDoor.ENTRANCE_GROUP, &"set_open", false)
	if is_instance_valid(player):
		# After the fire: back in the room, in front of the entrance door, back to the door.
		# After the elevator: in the corridor outside the door, back to it, looking out of the
		# building.
		var door: Node = get_tree().get_first_node_in_group(ExitDoor.ENTRANCE_GROUP)
		var place: StringName = &"place_player_outside" if _slip_by_elevator else &"place_player_inside"
		if door != null and door.has_method(place):
			door.call(place, player)
		player.set("is_crouching", false)
		(player.get_node("Head") as Node3D).rotation.x = 0.0


func _on_time_rewind_finished() -> void:
	# The mission names what to prevent; the player stays frozen until it is continued.
	go_to(Step.LEAK_MISSION)


func _turn_view(t: float, start_yaw: float, start_pitch: float, target: Vector2) -> void:
	if not is_instance_valid(player):
		return
	player.rotation.y = lerp_angle(start_yaw, target.x, t)
	(player.get_node("Head") as Node3D).rotation.x = lerpf(start_pitch, target.y, t)


func _start_fire_glow() -> void:
	get_tree().call_group(FireGlow.GROUP, &"start")


func _kill_fire_tween() -> void:
	if _fire_tween != null and _fire_tween.is_valid():
		_fire_tween.kill()


func _on_fire_announcement_finished() -> void:
	if current_step == Step.SLEEPY:
		_go_to_bed()
		return
	if current_step == Step.HOME_FIRE or current_step == Step.ELEVATOR_SLIP:
		# The text about the burning apartment is over: the clock runs back.
		go_to(Step.TIME_REWIND)
		return
	fire_announcement_finished.emit()
	# Screen 13 comes next and does not skip the briefing; the red glow stays on. The player
	# stays frozen until the message is continued.
	go_to(Step.MISSION2_INTRO)


func _on_phone_closed() -> void:
	_free_phone_out = false


func _put_phone_away() -> void:
	if not _free_phone_out:
		return
	_free_phone_out = false
	smartphone.close_phone()


func _on_flashlight_toggled(on: bool) -> void:
	if not is_instance_valid(player) or not "camera" in player:
		return
	PhoneFlashlight.set_on(player.camera as Camera3D, on)


## True while a mission screen (MessageScreen) or a phone notification (alert or Chat App
## message) is open: the townspeople stand still meanwhile.
func crowd_should_hold() -> bool:
	return message_screen.visible or smartphone.is_alert_mode() or smartphone.is_message_mode()


func _update_crowd_hold() -> void:
	var hold: bool = crowd_should_hold()
	if hold == _crowd_held:
		return
	_crowd_held = hold
	get_tree().call_group(TownEvacuation.GROUP, &"hold_crowd", hold)


func _freeze_player(frozen: bool) -> void:
	if is_instance_valid(player):
		player.can_move = not frozen


func _resume_player() -> void:
	# Wait one frame so the key that closed the message is not also handled by the player.
	await get_tree().process_frame
	_freeze_player(false)
