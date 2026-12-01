extends StaticBody2D

signal dps_updated(last_hit: float, measured_dps: float)

@onready var info_label: Label = $InfoLabel
@onready var body_rect: ColorRect = $BodyRect

var recent_hits: Array[Dictionary] = []
var flash_timer: float = 0.0
var last_damage: float = 0.0


func _process(delta: float) -> void:
	if flash_timer > 0.0:
		flash_timer -= delta
		if flash_timer <= 0.0 and body_rect:
			body_rect.color = Color(0.82, 0.28, 0.25, 1.0)
	_update_dps_readout()


func take_damage(amount: float) -> void:
	last_damage = amount
	recent_hits.append({"t": Time.get_ticks_msec() / 1000.0, "dmg": amount})
	flash_timer = 0.1
	if body_rect:
		body_rect.color = Color(1.0, 0.92, 0.4, 1.0)
	_update_dps_readout()


func _update_dps_readout() -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	var kept: Array[Dictionary] = []
	var total: float = 0.0
	for hit in recent_hits:
		if now - float(hit["t"]) <= 3.0:
			kept.append(hit)
			total += float(hit["dmg"])
	recent_hits = kept

	var dps: float = total / 3.0
	if info_label:
		info_label.text = "DUMMY\nLast: %.0f\nDPS (3s): %.1f" % [last_damage, dps]
	dps_updated.emit(last_damage, dps)
