class_name Diagnostics4V
extends RefCounted
## Phase 4V closed-alpha diagnostic summary. Plain text the player can read in full before deciding to copy or
## save it (Esc -> Diagnostics). It holds build / platform / settings / progress facts only: no save contents,
## no player or world name, no file paths, no account data. Nothing is sent anywhere by the game.

const VERSION := 1


## Builds the summary from a running ForestLanding (or null for the platform part only).
static func build(host) -> String:
	var L: Array[String] = []
	L.append("STARLiT closed-alpha diagnostic summary v%d" % VERSION)
	L.append("Generated (UTC): %s" % Time.get_datetime_string_from_system(true))
	L.append("")
	L.append("[Build]")
	L.append("sha: %s" % (String(host.build_sha) if host != null else "unknown"))
	L.append("engine: Godot %s" % String(Engine.get_version_info().string))
	L.append("renderer: %s" % String(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")))
	L.append("")
	L.append("[Platform]")
	L.append("os: %s · web: %s" % [OS.get_name(), "yes" if OS.has_feature("web") else "no"])
	L.append("video adapter: %s" % RenderingServer.get_video_adapter_name())
	L.append("window: %s · screen: %s" % [str(DisplayServer.window_get_size()), str(DisplayServer.screen_get_size())])
	L.append("fps now: %d · process ms: %.2f" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	L.append("static memory MB: %.1f · nodes: %d" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
	if host == null:
		return "\n".join(L)
	var s = host.menu_ui.settings if host.menu_ui != null else null
	if s != null:
		L.append("")
		L.append("[Settings]")
		L.append("graphics: %s · vsync: %s · fps limit: %d · ui scale: %.2f" % [s.graphics_preset, str(s.vsync), s.fps_limit, s.ui_scale])
		var vols: Array[String] = []
		for b in AudioBuses4V.BUSES:
			vols.append("%s %d" % [b, s.volume_for(b)])
		L.append("volumes: %s" % ", ".join(vols))
	var st: GameState1B = host.state
	L.append("")
	L.append("[Progress]")
	L.append("save version written: SaveV3 · planet: %s · location: %s" % [st.planet_id, st.location])
	if st.exp4q != null:
		var sum: Dictionary = st.exp4q.completion_summary()
		L.append("playtime min: %d · chapters %d/%d · discoveries %d/%d" % [int(sum.playtime_ms) / 60000,
			int(sum.chapters_done), int(sum.chapters_total), int(sum.discoveries_done), int(sum.discoveries_total)])
	var gp := st.guardians.progress_summary(st.guardian4r.capsule_state if st.guardian4r != null else "locked")
	L.append("guardians defeated: %d/3 · capsule: %s" % [int(gp.defeated), String(gp.capsule)])
	L.append("difficulty: %s · raid mode: %s" % [String(st.p2.difficulty), st.guardian4r.raid_mode if st.guardian4r != null else "-"])
	L.append("bag: %d/%d stacks · locker items: %d" % [st.bag.stacks.size(), st.bag.slots, st.locker.total()])
	var p: Vector3 = host.player.global_position
	L.append("explorer position: (%.0f, %.0f, %.0f)" % [p.x, p.y, p.z])
	L.append("world seed: %d" % int(st.frontier.world_seed if st.frontier.world_seed > 0 else FrontierState.DEFAULT_SEED))
	var zone := "spore moon" if st.planet_id != Phase2BState.HOME else MusicDirector4V.ambience_for(host.music.facts() if host.music != null else {})
	L.append("current zone: %s%s" % [zone, " · underground layer %s" % st.ug.current_layer if st.ug.is_underground() else ""])
	L.append("")
	L.append("[Audio / Art]")
	if host.music != null:
		var mr: Dictionary = host.music.report()
		L.append("music: %s (%s) · ambience: %s · voices: %d (peak %d, dropped %d)" % [mr.context, mr.music_source,
			mr.ambience, SfxSynth.active_voices(), SfxSynth.peak_voices, SfxSynth.dropped])
	var ar := AssetLibrary4V.report()
	L.append("delivered art slots: %d/%d" % [int(ar.filled), int(ar.slots)])
	L.append("")
	L.append("[Recent errors]")
	var errs := recent_errors(8)
	if errs.is_empty():
		L.append("none recorded" if not OS.has_feature("web") else "not readable in the browser (see the browser console)")
	else:
		L.append_array(errs)
	return "\n".join(L)


## Last `n` ERROR / SCRIPT ERROR lines of this run's log file (native builds with file logging), with the user
## data folder replaced so no personal path leaves the machine.
static func recent_errors(n: int) -> Array[String]:
	var out: Array[String] = []
	var path := "user://logs/godot.log"
	if OS.has_feature("web") or not FileAccess.file_exists(path):
		return out
	var lines := FileAccess.get_file_as_string(path).split("\n")
	var home := OS.get_user_data_dir()
	for ln in lines:
		if ln.begins_with("ERROR") or ln.begins_with("SCRIPT ERROR") or ln.begins_with("USER ERROR"):
			out.append(ln.replace(home, "<user>").replace("user://", "<user>/").substr(0, 220))
	return out.slice(maxi(0, out.size() - n))


## Lines that must never appear in a summary (QA): absolute paths, the player/world names, raw save JSON.
static func leaks(text: String, host) -> Array[String]:
	var out: Array[String] = []
	if text.contains(OS.get_user_data_dir()) or text.contains("user://"):
		out.append("user data path")
	if text.contains("\"bag\"") or text.contains("save_version\""):
		out.append("save JSON")
	if host != null and host.state.exp4q != null:
		for k in ["player_name", "world_name"]:
			var v := String(host.state.exp4q.get(k)) if host.state.exp4q.get(k) != null else ""
			if v.length() >= 3 and not v in ["Explorer", "Verdant Moon"] and text.contains(v):
				out.append(k)
	return out
