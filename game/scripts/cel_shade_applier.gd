extends Node
class_name CelShadeApplier

# Applies cel-shade material per *surface* (preserving each surface's
# original albedo color & texture from the FBX import) and adds a black
# inverted-hull outline as a material_overlay. Palette values are LIGHTING
# parameters (shadow/mid/lit ramp colors, rim, outline) — they shape the
# stylized shading but do NOT replace the source color, so a fully-textured
# zombie keeps its texture and a per-surface albedo_color stays intact.

const CEL_SHADE_MATERIAL := preload("res://materials/cel_shade_default.tres")
const OUTLINE_MATERIAL := preload("res://materials/outline_default.tres")

static func apply(root: Node, palette: Dictionary = {}) -> void:
	# palette keys (all optional):
	#   "tint" Color           — extra multiplier on top of source color (default = white)
	#   "shadow" Color         — shadow band color (multiplied with ALBEDO)
	#   "mid" Color            — mid band color
	#   "lit" Color            — lit band color
	#   "rim_color" Color      — anime rim highlight tint
	#   "rim_strength" float   — rim intensity 0..2
	#   "outline_color" Color  — outline color (default near-black)
	#   "outline_thickness" float — view-space offset 0..0.05
	if root == null:
		return
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.push_back(child)
		if node is MeshInstance3D and not node.has_meta("cel_shade_applied"):
			_shade_one(node, palette)
			node.set_meta("cel_shade_applied", true)

static func _shade_one(mi: MeshInstance3D, palette: Dictionary) -> void:
	if mi.mesh == null:
		return
	# Outline as a single uniform overlay across all surfaces.
	var outline: ShaderMaterial = OUTLINE_MATERIAL.duplicate() as ShaderMaterial
	if palette.has("outline_color"):
		outline.set_shader_parameter("outline_color", palette["outline_color"])
	# Outline thickness is the per-actor base * the player's global setting.
	# Without a per-actor value we still scale the shader's default by the mult.
	# Default base matches the shader's baseline of 0.012 — palettes that
	# don't specify their own thickness no longer start thicker than spec.
	var base_thickness: float = float(palette.get("outline_thickness", 0.012))
	var gs = null
	if Engine.get_main_loop() != null:
		gs = Engine.get_main_loop().get_root().get_node_or_null("GameState")
	var mult: float = float(gs.cel_outline_mult()) if gs != null and gs.has_method("cel_outline_mult") else 1.0
	outline.set_shader_parameter("outline_thickness", clamp(base_thickness * mult, 0.0, 0.10))
	mi.material_overlay = outline

	# Important: clear material_override (a previous call may have set it).
	# material_override masks per-surface materials and would defeat the
	# per-surface color preservation we are about to wire up.
	mi.material_override = null

	var n: int = mi.mesh.get_surface_count()
	for i in n:
		var src: Material = mi.get_active_material(i)
		var cel: ShaderMaterial = CEL_SHADE_MATERIAL.duplicate() as ShaderMaterial
		_inherit_albedo(cel, src, palette)
		_apply_lighting(cel, palette)
		mi.set_surface_override_material(i, cel)

static func _inherit_albedo(cel: ShaderMaterial, src: Material, palette: Dictionary) -> void:
	# Default: preserve the source's albedo color and texture verbatim.
	# `tint` in the palette is treated as a *multiplier* — leave it at white
	# (or omit it) to keep the original color intact.
	var color: Color = Color(1, 1, 1, 1)
	var tex: Texture2D = null
	var has_source := false
	if src is BaseMaterial3D:
		var bm := src as BaseMaterial3D
		color = bm.albedo_color
		tex = bm.albedo_texture
		has_source = true
	if palette.has("tint"):
		color = color * (palette["tint"] as Color)
	# If the surface has no usable source material (primitive mesh with no
	# StandardMaterial3D) AND the caller didn't provide a tint, color stays
	# white — the cel ramp alone defines its look.
	cel.set_shader_parameter("albedo_tint", color)
	if tex != null:
		cel.set_shader_parameter("albedo_texture", tex)
		cel.set_shader_parameter("use_texture", 1.0)
	else:
		cel.set_shader_parameter("use_texture", 0.0)

static func _apply_lighting(cel: ShaderMaterial, palette: Dictionary) -> void:
	# Lighting preset multipliers from GameState — applied to shadow + lit
	# bands so the player can dial in soft / standard / hard contrast.
	var gs = null
	if Engine.get_main_loop() != null:
		gs = Engine.get_main_loop().get_root().get_node_or_null("GameState")
	var sm: float = float(gs.cel_shadow_mult()) if gs != null and gs.has_method("cel_shadow_mult") else 1.0
	var lm: float = float(gs.cel_lit_mult()) if gs != null and gs.has_method("cel_lit_mult") else 1.0
	if palette.has("shadow"):
		var s: Color = palette["shadow"]
		cel.set_shader_parameter("shadow_color", Color(s.r * sm, s.g * sm, s.b * sm, s.a))
	if palette.has("mid"):
		cel.set_shader_parameter("mid_color", palette["mid"])
	if palette.has("lit"):
		var l: Color = palette["lit"]
		cel.set_shader_parameter("lit_color", Color(l.r * lm, l.g * lm, l.b * lm, l.a))
	if palette.has("rim_color"):
		cel.set_shader_parameter("rim_color", palette["rim_color"])
	if palette.has("rim_strength"):
		cel.set_shader_parameter("rim_strength", palette["rim_strength"])

# Retroactive update — sweeps the live tree under `root` and rewrites
# outline_thickness AND shadow/lit colors on every cel-shaded mesh using the
# CURRENT GameState preset values. Called from set_cel_outline_preset /
# set_cel_lighting_preset so toggling Settings updates visuals on the fly.
# Uses meta tags ("_base_outline" / "_base_shadow" / "_base_lit") set on the
# MeshInstance3D the first time we touch it so successive calls scale the
# ORIGINAL palette values, not the already-modified ones.
static func update_global_settings(root: Node) -> void:
	# Walks the WHOLE tree from root, rewriting outline_thickness + shadow/lit
	# colors on every cel-shaded MeshInstance3D using the current GameState
	# preset values. If `root` is null, falls back to the SceneTree root
	# (covers the case where caller passed current_scene before scene swap).
	var gs = null
	if Engine.get_main_loop() != null:
		gs = Engine.get_main_loop().get_root().get_node_or_null("GameState")
	if gs == null:
		return
	if root == null:
		root = Engine.get_main_loop().get_root() if Engine.get_main_loop() != null else null
	if root == null:
		return
	var omult: float = float(gs.cel_outline_mult())
	var sm: float = float(gs.cel_shadow_mult())
	var lm: float = float(gs.cel_lit_mult())
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.push_back(child)
		if not (node is MeshInstance3D):
			continue
		var mi := node as MeshInstance3D
		# Outline overlay
		if mi.material_overlay is ShaderMaterial:
			var ovr: ShaderMaterial = mi.material_overlay as ShaderMaterial
			var base_o: float = float(mi.get_meta("_base_outline", 0.025))
			if not mi.has_meta("_base_outline"):
				base_o = float(ovr.get_shader_parameter("outline_thickness")) if ovr.get_shader_parameter("outline_thickness") != null else 0.025
				mi.set_meta("_base_outline", base_o)
			ovr.set_shader_parameter("outline_thickness", clamp(base_o * omult, 0.0, 0.10))
		# Per-surface shadow/lit color scaling
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.get_surface_override_material(i)
			if not (m is ShaderMaterial):
				continue
			var sm_mat: ShaderMaterial = m as ShaderMaterial
			var meta_s: String = "_base_shadow_%d" % i
			var meta_l: String = "_base_lit_%d" % i
			var base_s: Color = mi.get_meta(meta_s, sm_mat.get_shader_parameter("shadow_color")) if sm_mat.get_shader_parameter("shadow_color") != null else Color(1,1,1,1)
			var base_l: Color = mi.get_meta(meta_l, sm_mat.get_shader_parameter("lit_color")) if sm_mat.get_shader_parameter("lit_color") != null else Color(1,1,1,1)
			if not mi.has_meta(meta_s):
				mi.set_meta(meta_s, base_s)
			if not mi.has_meta(meta_l):
				mi.set_meta(meta_l, base_l)
			sm_mat.set_shader_parameter("shadow_color", Color(base_s.r * sm, base_s.g * sm, base_s.b * sm, base_s.a))
			sm_mat.set_shader_parameter("lit_color", Color(base_l.r * lm, base_l.g * lm, base_l.b * lm, base_l.a))

# Resize the inverted-hull outline thickness across every cel-shaded mesh
# under `root`. Used by HUD to make the player's outline thicken with boss
# streak. Values clamp to a sane range so we don't get a giant black blob.
static func set_outline_thickness(root: Node, thickness: float) -> void:
	thickness = clamp(thickness, 0.0, 0.10)
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.push_back(child)
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.material_overlay is ShaderMaterial:
				(mi.material_overlay as ShaderMaterial).set_shader_parameter("outline_thickness", thickness)

static func set_damage_flash(root: Node, amount: float) -> void:
	# Pulse damage_flash on every per-surface ShaderMaterial we set up.
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.push_back(child)
		if node is MeshInstance3D and node.mesh != null:
			var mi := node as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				var m: Material = mi.get_surface_override_material(i)
				if m is ShaderMaterial:
					(m as ShaderMaterial).set_shader_parameter("damage_flash", amount)
