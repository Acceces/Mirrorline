class_name InfoText
extends RefCounted
## Tooltip texts for game things (weapons, hulls, enemies). Specifics live here so
## panels can stay at-a-glance. Format per docs/ui_style.md: description, then
## pros / notes / cons; multipliers as "1.5x".


## `hp_size` >= 0: describe the weapon as fitted to a hardpoint of that size (missiles scale).
static func weapon(base: WeaponDef, hp_size := -1) -> String:
	var w := base.for_hardpoint(hp_size) if hp_size >= 0 else base
	var notes: Array = []
	match w.kind:
		WeaponDef.Kind.MISSILE:
			notes.append("Damage %s per hit, one every %s s" % [_num(w.damage), _num(snappedf(w.stream_interval(), 0.1))])
		_:
			notes.append("Damage %s per hit, one every %s s" % [_num(w.damage), _num(w.fire_interval)])
			if w.charge_time > 0.0:
				notes.append("Charges %s s before each shot" % _num(w.charge_time))
	if w.kind != WeaponDef.Kind.MISSILE:
		notes.append("Muzzle speed %s m/s" % UiStyle.fmt_int(w.muzzle_speed))
	notes.append("Range %.1f km" % (w.max_range / 1000.0))
	return Tooltips.compose(w.description, Array(w.pros), notes, Array(w.cons))


static func _num(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return UiStyle.fmt_int(v)
	return ("%.2f" % v).rstrip("0").rstrip(".")
