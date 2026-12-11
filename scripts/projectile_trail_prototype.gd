extends Trail3D

const LEGACY_EFFECTS_FLAG := "--legacy-projectile-effects"


func _init() -> void:
	lifetime = 0.28
	min_section_length = 0.06
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	width_curve = Curve.new()
	width_curve.add_point(Vector2(0.0, 1.0))
	width_curve.add_point(Vector2(1.0, 0.0))
