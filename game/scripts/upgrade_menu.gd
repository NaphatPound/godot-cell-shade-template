extends CanvasLayer

# Branch upgrade overlay — shown after the player rests at a Branch. Lists
# three upgrades, each costing runes from GameState. Closes on Esc / B / E.

@onready var hp_btn: Button = $Root/Panel/V/Buttons/HP
@onready var dmg_btn: Button = $Root/Panel/V/Buttons/DMG
@onready var sta_btn: Button = $Root/Panel/V/Buttons/STA
@onready var hp_potion_btn: Button = $Root/Panel/V/Buttons/HpPotion
@onready var sta_potion_btn: Button = $Root/Panel/V/Buttons/StaminaPotion
@onready var resolve_btn: Button = $Root/Panel/V/Buttons/ResolveSpark
@onready var ember_btn: Button = $Root/Panel/V/Buttons/EmberOfWrath
@onready var sync_btn: Button = $Root/Panel/V/Buttons/FragmentOfSync
@onready var veil_btn: Button = $Root/Panel/V/Buttons/AetherVeil
@onready var marrow_btn: Button = $Root/Panel/V/Buttons/MarrowDraught
@onready var catalyst_btn: Button = $Root/Panel/V/Buttons/RuneCatalyst
@onready var done_btn: Button = $Root/Panel/V/Buttons/Done
@onready var rune_label: Label = $Root/Panel/V/Header/Runes

const HP_POTION_COST: int = 25
const STA_POTION_COST: int = 15
const RESOLVE_COST: int = 12
const EMBER_COST: int = 40
const SYNC_COST: int = 35
const VEIL_COST: int = 30
const MARROW_COST: int = 25
const CATALYST_COST: int = 50

var _open: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	hp_btn.pressed.connect(_buy_hp)
	dmg_btn.pressed.connect(_buy_dmg)
	sta_btn.pressed.connect(_buy_sta)
	hp_potion_btn.pressed.connect(_buy_hp_potion)
	sta_potion_btn.pressed.connect(_buy_sta_potion)
	resolve_btn.pressed.connect(_buy_resolve)
	ember_btn.pressed.connect(_buy_ember)
	sync_btn.pressed.connect(_buy_sync)
	veil_btn.pressed.connect(_buy_veil)
	marrow_btn.pressed.connect(_buy_marrow)
	catalyst_btn.pressed.connect(_buy_catalyst)
	done_btn.pressed.connect(close)
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.connect("upgrades_changed", _refresh)
		gs.connect("runes_changed", _refresh.unbind(1))

func open() -> void:
	if _open:
		return
	_open = true
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()
	hp_btn.grab_focus()

func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		close()

func _buy_hp() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.buy_hp()
		_apply_to_player()

func _buy_dmg() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.buy_dmg()

func _buy_sta() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.buy_sta()
		_apply_to_player()

func _apply_to_player() -> void:
	# Hot-apply HP/STA caps to the live player so the upgrade reads
	# instantly instead of only on the next scene reload.
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	for p in get_tree().get_nodes_in_group("player"):
		var new_max_hp: int = 100 + gs.hp_level * gs.HP_PER_LEVEL
		var new_max_sta: float = 100.0 + gs.sta_level * gs.STA_PER_LEVEL
		var hp_diff: int = new_max_hp - int(p.MAX_HP)
		var sta_diff: float = new_max_sta - float(p.MAX_STAMINA)
		p.MAX_HP = new_max_hp
		p.MAX_STAMINA = new_max_sta
		if hp_diff > 0:
			p.hp = min(new_max_hp, p.hp + hp_diff)
		if sta_diff > 0:
			p.stamina = min(new_max_sta, p.stamina + sta_diff)
		p.emit_signal("hp_changed", p.hp, p.MAX_HP)
		p.emit_signal("stamina_changed", p.stamina, p.MAX_STAMINA)

func _refresh() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	rune_label.text = "✦  RUNES  %d" % gs.runes
	hp_btn.text  = "+%d MAX HP        Lv %d → %d        cost %d" % [gs.HP_PER_LEVEL, gs.hp_level, gs.hp_level + 1, gs.cost_for_next(gs.hp_level)]
	dmg_btn.text = "+%d ATTACK DMG    Lv %d → %d        cost %d" % [gs.DMG_PER_LEVEL, gs.dmg_level, gs.dmg_level + 1, gs.cost_for_next(gs.dmg_level)]
	sta_btn.text = "+%d MAX STAMINA   Lv %d → %d        cost %d" % [int(gs.STA_PER_LEVEL), gs.sta_level, gs.sta_level + 1, gs.cost_for_next(gs.sta_level)]
	hp_btn.disabled  = not gs.can_afford(gs.hp_level)
	dmg_btn.disabled = not gs.can_afford(gs.dmg_level)
	sta_btn.disabled = not gs.can_afford(gs.sta_level)
	hp_potion_btn.disabled  = gs.runes < HP_POTION_COST
	sta_potion_btn.disabled = gs.runes < STA_POTION_COST
	resolve_btn.disabled    = gs.runes < RESOLVE_COST
	ember_btn.disabled      = gs.runes < EMBER_COST or gs.wrath_seconds_left > 0.0
	sync_btn.disabled       = gs.runes < SYNC_COST or gs.sync_seconds_left > 0.0
	veil_btn.disabled       = gs.runes < VEIL_COST or gs.veil_seconds_left > 0.0
	marrow_btn.disabled     = gs.runes < MARROW_COST or gs.marrow_seconds_left > 0.0
	catalyst_btn.disabled   = gs.runes < CATALYST_COST or gs.catalyst_kills_left > 0

func _spend(amount: int) -> bool:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or gs.runes < amount:
		return false
	gs.runes -= amount
	gs.emit_signal("runes_changed", gs.runes)
	gs.save_now()
	_refresh()
	return true

func _buy_hp_potion() -> void:
	if not _spend(HP_POTION_COST):
		return
	for p in get_tree().get_nodes_in_group("player"):
		if p.has_method("heal"):
			p.heal(int(p.MAX_HP), 0.0)
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("pickup")

func _buy_sta_potion() -> void:
	if not _spend(STA_POTION_COST):
		return
	for p in get_tree().get_nodes_in_group("player"):
		if p.has_method("heal"):
			p.heal(0, p.MAX_STAMINA)
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("pickup")

func _buy_resolve() -> void:
	if not _spend(RESOLVE_COST):
		return
	for p in get_tree().get_nodes_in_group("player"):
		if "resolve" in p and "MAX_RESOLVE" in p:
			p.resolve = min(p.MAX_RESOLVE, p.resolve + 1)
			p.emit_signal("resolve_changed", p.resolve, p.MAX_RESOLVE)
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("pickup")

func _buy_ember() -> void:
	if not _spend(EMBER_COST):
		return
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.grant_wrath()
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("portal")

func _buy_sync() -> void:
	if not _spend(SYNC_COST):
		return
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.grant_sync()
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("portal")

func _buy_veil() -> void:
	if not _spend(VEIL_COST):
		return
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.grant_veil()
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("portal")

func _buy_marrow() -> void:
	if not _spend(MARROW_COST):
		return
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.grant_marrow()
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("portal")

func _buy_catalyst() -> void:
	if not _spend(CATALYST_COST):
		return
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.grant_catalyst()
	var sfx := get_node_or_null("/root/SfxBank")
	if sfx != null:
		sfx.play("portal")
