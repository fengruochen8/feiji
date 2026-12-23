extends SceneTree
## V1.7 Playables UI contract. The host is a local RefCounted fake: it exposes
## the bridge fields used by game/ui/playables.gd and keeps every save in memory.
class FakeHost extends RefCounted:
	var portrait := true
	var canSave := true
	var sound := true
	var english := true
	var updates: Array = []
	var saves: Array[String] = []
	func update(payload: String) -> void:
		updates.append(JSON.parse_string(payload))
	func writeSave(payload: String, best: int) -> bool:
		assert(payload.contains("best_kills="+str(best)))
		saves.append(payload)
		return canSave
	func blockSave() -> void:
		canSave = false

var app
var bridge := FakeHost.new()
var portable
var issues: Array[String] = []
const PROFILE = "res://../artifacts/v172/playables-test.cfg"

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		print("FAIL ", label)
		issues.append(label)

func tick(dt := .1) -> Dictionary:
	portable.tick(app, dt)
	return bridge.updates.back() if not bridge.updates.is_empty() else {}

func tap(key: String) -> void:
	portable.event(app, ["tap", key])
	tick()

func run() -> void:
	var profile := ProjectSettings.globalize_path(PROFILE)
	if FileAccess.file_exists(profile):
		DirAccess.remove_absolute(profile)
	app = load("res://flight.tscn").instantiate()
	app.profile_path = profile
	root.add_child(app)
	app.set_physics_process(false)
	# Install the in-memory bridge after regular initialization so no user:// or
	# pilot profile is ever written by this test.
	app.host = bridge
	app.hosted = true
	app.english = true
	portable = app.portable

	var view := tick()
	check(portable.active and view.get("flying", true) == false and "combat" in view.get("keysList", []), "portrait host publishes start menu")
	tap("map")
	view = tick()
	check(app.panel.menu == "map" and "confirm" in view.get("keysList", []), "portrait map menu routes through host")
	tap("close")

	# Enter an actual combat sortie, then exercise held/released Playables pads.
	tap("combat")
	view = tick()
	check(app.state == "fly" and view.get("flying", false) and "gun" in view.get("keysList", []), "portrait flight buttons are published")
	portable.event(app, ["down", "boost"])
	portable.event(app, ["down", "gun"])
	check(app.panel.touches.get(-10, "") == "boost" and app.panel.touches.get(-12, "") == "gun", "host down holds flight controls")
	portable.event(app, ["up", "boost"])
	portable.event(app, ["up", "gun"])
	check(not app.panel.touches.has(-10) and not app.panel.touches.has(-12), "host up releases flight controls")

	# A native host pause keeps the state paused through resume until the player
	# explicitly taps the in-game resume action.
	app.battle.kills=2
	app._on_host_event(["pause"])
	check(app.best_kills==2 and bridge.saves.back().contains("best_kills=2"),"best single sortie kill count persists with score")
	check(app.state == "pause" and app.get_tree().paused and app.panel.touches.is_empty(), "host pause clears held input")
	app._on_host_event(["resume"])
	check(app.state == "pause" and not app.get_tree().paused, "host resume restores loop without bypassing pause menu")
	tick()
	tap("resume")
	check(app.state == "fly", "portrait resume action returns to sortie")

	bridge.portrait = false
	tick()
	check(not portable.active and app.panel.touches.is_empty(), "landscape switch hides portable controls and clears input")
	bridge.portrait = true
	view = tick()
	check(portable.active and view.get("flying", false), "portrait switch restores live flight menu")

	app.action("home")
	tick()
	app.campaign.gear.points = 999
	tap("workshop")
	view = tick()
	check(app.panel.menu == "workshop" and "confirm" in view.get("keysList", []), "portrait workshop menu is available")
	var before: int = int(app.campaign.gear.levels[0])
	tap("part0")
	tap("confirm")
	check(app.campaign.gear.levels[0] == before + 1 and not bridge.saves.is_empty(), "workshop upgrade uses host save bridge")
	tap("close")

	# Use the real state transition to expose debrief actions, without forging a
	# completion record or persisting it outside the fake host.
	app.combat = true
	app.flight_time=52.7
	app.battle.elapsed=50.7
	app.change_mode("won")
	view = tick()
	check(view.sub.begins_with("50.7 s"), "debrief excludes the post-victory flypast")
	check(app.state == "won" and "next" in view.get("keysList", []) and "workshop" in view.get("keysList", []), "combat settlement is published to portrait host")
	tap("workshop")
	check(app.panel.menu == "workshop", "settlement workshop action routes correctly")

	# Let the audio mixing thread release the last active sound before teardown.
	app.mix.active=false
	app.queue_free()
	await create_timer(.3).timeout
	for frame in 4:
		await process_frame
	quit(0 if issues.is_empty() else 1)
