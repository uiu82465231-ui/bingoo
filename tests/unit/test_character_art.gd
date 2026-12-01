extends RefCounted
## CharacterArt swap table: every slot the game uses resolves to a texture,
## new painted frames keep the canvas/pivot contract (feet on the pivot row,
## Lumen centred), and forcing placeholders brings the old art back.


func _lowest_row(img: Image) -> int:
	for y in range(img.get_height() - 1, -1, -1):
		for x in range(0, img.get_width(), 2):
			if img.get_pixel(x, y).a > 0.5:
				return y
	return -1


func run(t) -> void:
	var table := CharacterArt.table()
	t.check(table.has("explorer") and table.has("lumen") and table.has("emberling"), "swap table lists explorer, Lumen and Emberling")
	var slots := 0
	for character: String in table:
		for slot: String in table[character]:
			slots += 1
			var e: Dictionary = table[character][slot]
			var tex := CharacterArt.texture(character, slot)
			var manifest_placeholder := not String(e.placeholder).begins_with("res://")
			t.check(tex != null or (manifest_placeholder and not CharacterArt.has_art(character, slot)),
				"%s/%s resolves to a texture" % [character, slot])
			if not CharacterArt.has_art(character, slot):
				continue
			var img := (load(String(e.art)) as Texture2D).get_image()
			if e.has("canvas"):
				t.check(img.get_width() == int(e.canvas[0]) and img.get_height() == int(e.canvas[1]),
					"%s/%s canvas %s" % [character, slot, str(e.canvas)], "%dx%d" % [img.get_width(), img.get_height()])
			var low := _lowest_row(img)
			match e.pivot:
				"bottom_center":
					t.check(low >= img.get_height() - 2, "%s/%s feet on the canvas floor (pivot row)" % [character, slot], "lowest row %d" % low)
				"center":
					t.check(low < img.get_height() - 8 and low > img.get_height() / 2, "%s/%s centred with room below" % [character, slot])
				_:
					if e.pivot is Array:
						t.check(absi(low - int(e.pivot[1])) <= 3, "%s/%s feet at pivot row %d" % [character, slot, int(e.pivot[1])], "lowest row %d" % low)
	t.check(slots == 23, "23 slots (10 explorer, 12 Lumen, 1 Emberling)", "got %d" % slots)
	# Explorer helmet stays the same size: every standing combat pose has the
	# same canvas, so its helmet comes from one rig radius (checked in the
	# painter); here the poses must share one canvas size.
	var sizes := {}
	for slot in ["idle", "run", "run_2", "dash", "shoot", "hit", "mine", "interact"]:
		if CharacterArt.has_art("explorer", slot):
			var tex := CharacterArt.texture("explorer", slot)
			sizes[Vector2i(tex.get_width(), tex.get_height())] = true
	t.check(sizes.size() <= 1, "explorer combat poses share one canvas", str(sizes.keys()))
	CharacterArt.force_placeholder = true
	var ph := CharacterArt.texture("explorer", "idle")
	t.check(ph != null and ph.resource_path.contains("starlit_night/actors"), "force_placeholder shows the old explorer art")
	t.check(CharacterArt.report().explorer.size() == 10, "report lists every slot as placeholder when forced")
	CharacterArt.force_placeholder = false
