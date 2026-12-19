extends "res://tests/integration/test_forest_landing.gd"
## Phase 4V V1 / V7: stable-ID asset slots with fallback, in the main scene.
##   - 131 slots load; with nothing delivered every caller keeps its current art (no missing-texture errors);
##   - a delivered Lumen sheet (synthetic, written under user://) is sliced into its states / frames and used by
##     the pet, at the slot scale; removing it falls back to the 4D frames;
##   - a delivered explorer sheet replaces the 4D frames (cut / harvest rows used for those tool families) and
##     shows the held tool from the real owned tool; a delivered weapon replaces the 4U sprite at half scale;
##   - a Guardian with only some poses delivered keeps the complete night-pack set (no mixed scales).

const T_SAVE := "user://test_saves/asset_pipeline_4v.json"
const DIR := "user://test_saves/assets_4v/"


func run(runner) -> void:
	t = runner
	DirAccess.make_dir_recursive_absolute(DIR)
	AssetLibrary4V.clear_test_overrides()
	_fallbacks()
	_strip_layout()
	_sheet_slicing()
	await _boot()
	scene.save_path = T_SAVE
	scene.saver = SaveService.new(T_SAVE)
	scene.autosave = false
	scene.enemy.ai_enabled = false
	await _in_scene()
	AssetLibrary4V.clear_test_overrides()
	scene.queue_free()
	await t.process_frame


func _write_sheet(id: String, path: String, mutate_cell := Vector2i(-1, -1)) -> void:
	var s := AssetLibrary4V.slot(id)
	var fw := int(s.frame[0])
	var fh := int(s.frame[1])
	var img := Image.create(fw * int(s.cols), fh * int(s.rows), false, Image.FORMAT_RGBA8)
	var row := 0
	for st in s.states:
		for c in int(st.frames):
			if Vector2i(c, row) == mutate_cell:
				continue
			img.fill_rect(Rect2i(c * fw + fw / 2 - 12, row * fh + maxi(0, int(s.pivot[1]) - 40), 24, 40), Color(0.4, 0.9, 0.8, 1.0))
		row += 1
	img.save_png(path)


func _fallbacks() -> void:
	var rep := AssetLibrary4V.report()
	t.check(int(rep.slots) == 131 and int(rep.filled) == 0, "131 slots, none delivered yet", str(rep))
	var w := AssetLibrary4V.texture("weapon.pulse_rifle")
	t.check(w != null and w.get_width() == 40 and String(AssetLibrary4V.served["weapon.pulse_rifle"]) == "fallback", "weapon slot falls back to the 4U 40x16 sprite")
	t.check(AssetLibrary4V.pixel_size("weapon.pulse_rifle", 0.012) == 0.012, "fallback keeps the old scale")
	var tl := AssetLibrary4V.texture("tool.mining_tool")
	t.check(tl != null and tl.get_width() == 40, "tool slot falls back to the tools_4u sprite")
	t.check(AssetLibrary4V.sheet_frames("player.explorer").is_empty() and AssetLibrary4V.sheet_frames("companion.lumen").is_empty(), "undelivered sheets return {} (callers keep the 4D frames)")
	t.check(AssetLibrary4V.texture("no.such.slot") == null and AssetLibrary4V.texture("env.forest.fern_1") == null, "unknown / no-fallback slots return null without errors")
	t.check(AssetLibrary4V.pending.has("weapon.pulse_rifle") and AssetLibrary4V.pending.has("player.explorer"), "asked-for slots are listed as pending")
	var g := AssetLibrary4V.texture("guardian.vespara.idle_01")
	t.check(g != null and g.get_width() == 224, "Guardian pose falls back to the night-pack sprite")


func _sheet_slicing() -> void:
	var p := DIR + "lumen_sheet.png"
	_write_sheet("companion.lumen", p)
	AssetLibrary4V.test_overrides["companion.lumen"] = p
	var fr := AssetLibrary4V.sheet_frames("companion.lumen")
	var s := AssetLibrary4V.slot("companion.lumen")
	var ok := fr.size() == (s.states as Array).size()
	for st in s.states:
		if not fr.has(String(st.name)) or (fr[String(st.name)] as Array).size() != int(st.frames):
			ok = false
	t.check(ok, "delivered Lumen sheet slices into %d states with the listed frame counts" % fr.size())
	var at: AtlasTexture = fr["follow"][2]
	t.check(at.region == Rect2(2 * 96, 1 * 96, 96, 96), "frame regions follow the sheet layout (follow #3 = col 2 row 1)", str(at.region))
	t.check(is_equal_approx(AssetLibrary4V.pixel_size("companion.lumen", 0.0072), 0.0084), "delivered art uses the slot scale")


func _in_scene() -> void:
	# Lumen with the delivered sheet.
	scene.pet._load_anim4d()
	t.check(scene.pet.anim_source == "slot:companion.lumen", "the pet loads the delivered Lumen sheet")
	AssetLibrary4V.test_overrides.erase("companion.lumen")
	scene.pet._load_anim4d()
	t.check(scene.pet.anim_source == "4d" and scene.pet._anim4d_loaded, "without it the pet falls back to the 4D frames")
	# Explorer sheet + tools.
	var vis: PlayerVisual = player.visual
	var p := DIR + "explorer_sheet.png"
	_write_sheet("player.explorer", p)
	AssetLibrary4V.test_overrides["player.explorer"] = p
	vis._load_anim4d()
	t.check(vis.anim_source == "slot:player.explorer" and is_equal_approx(vis.anim_pixel_size, 0.0149), "the explorer loads the delivered sheet at its slot scale")
	state.res4j.grant_tool("energy_cutter")
	vis.set_tool(state.res4j.best_tool_id("cutting"), "cutting")
	vis.set_override(&"mine")
	await t.physics_frames(4)
	t.check(vis.tool_id == "energy_cutter" and vis._anim4d_state == "cut" and vis.tool_visible, "cutting with the delivered sheet: cut pose + Energy Cutter in hand", "%s %s %s" % [vis.tool_id, vis._anim4d_state, vis.tool_visible])
	vis.set_override(&"")
	await t.physics_frames(3)
	t.check(not vis.tool_visible, "tool put away after the action")
	AssetLibrary4V.test_overrides.erase("player.explorer")
	vis._load_anim4d()
	vis.set_override(&"mine")
	await t.physics_frames(3)
	t.check(vis.anim_source == "4d" and not vis.tool_visible, "4D fallback frames: no tool overlay (the mine frames paint their own pick)")
	vis.set_override(&"")
	await t.physics_frames(2)
	# Delivered weapon: half scale.
	var wp := DIR + "pulse_rifle.png"
	var wimg := Image.create(80, 32, false, Image.FORMAT_RGBA8)
	wimg.fill_rect(Rect2i(8, 12, 62, 12), Color(0.4, 0.4, 0.45, 1))
	wimg.save_png(wp)
	AssetLibrary4V.test_overrides["weapon.pulse_rifle"] = wp
	vis.weapon_id = ""
	vis.set_weapon("pulse_rifle", Color(0.35, 0.92, 1.0))
	t.check(vis._weapon_sprite.texture.get_width() == 80 and is_equal_approx(vis._weapon_sprite.pixel_size, 0.006), "delivered 80x32 weapon replaces the 4U sprite at half pixel size")
	AssetLibrary4V.test_overrides.erase("weapon.pulse_rifle")
	vis.weapon_id = ""
	vis.set_weapon("pulse_rifle", Color(0.35, 0.92, 1.0))
	t.check(vis._weapon_sprite.texture.get_width() == 40, "and back to the 4U sprite without it")
	# Partial Guardian set -> night pack kept.
	var gp := DIR + "guardian_vespara_idle_01.png"
	var gimg := Image.create(384, 384, false, Image.FORMAT_RGBA8)
	gimg.fill_rect(Rect2i(150, 200, 80, 160), Color(0.7, 0.2, 0.5, 1))
	gimg.save_png(gp)
	AssetLibrary4V.test_overrides["guardian.vespara.idle_01"] = gp
	var b := GuardianBoss.new()
	b.guardian_id = "vespara"
	b._load_sprites()
	t.check(b.art_source == "night" and (b._textures["idle_01"] as Texture2D).get_width() == 224, "only 1 of 6 Vespara poses delivered: the complete night-pack set stays (no mixed scales)")
	b.free()

func _strip_layout() -> void:
	var bad := DIR+"old_single.png"
	Image.create(64,64,false,Image.FORMAT_RGBA8).save_png(bad)
	AssetLibrary4V.test_overrides["vfx.1"] = bad
	t.check(AssetLibrary4V.sheet_frames("vfx.1").is_empty(), "legacy single VFX cell cannot become six clipped frames")
	AssetLibrary4V.clear_test_overrides()
	for i in range(1,10):
		var id := "vfx.%d"%i if i<=4 else "env.cave.l%d_kit"%(i-4)
		var count := 6 if i<=4 else 4
		var edge := 64 if i<=4 else 128
		var path := DIR+"strip_%d.png"%i
		_write_sheet(id,path)
		AssetLibrary4V.test_overrides[id] = path
		var cells: Array = AssetLibrary4V.sheet_frames(id).get("burst" if i<=4 else "props",[])
		t.check(cells.size()==count and cells[-1].region==Rect2((count-1)*edge,0,edge,edge), id+" horizontal strip reaches the last cell")
	AssetLibrary4V.clear_test_overrides()
