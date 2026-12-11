class_name NetSnapshot
extends RefCounted
## Packs your flyer for the friend's PC and unpacks theirs (online play), little-endian:
##   STATE (72 bytes, state_rate a second): the kite's pose and velocity, its state and life
##         number, the inputs, the line numbers, how far the kite is lifted or shrunk, and the
##         helper.
##   LINE  (8 + 12 per point, line_rate a second): points evenly spaced along the line.
## Both are stamped with the shared clock: seconds since the match began on the server clock.

const VERSION := 1
const STATE_SIZE := 72
## Points sent along the line, hand to kite.
const LINE_POINTS := 7

const PULL := 1
const REEL := 2
const RATCHET := 4
const HELPER := 8
const PACKING := 16
const CONTROLS := 32
const LAUNCHING := 64
const NOSEDIVE := 128
const HAS_LINE := 256


static func encode_state(f: Flyer, t: float) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_u8(VERSION)
	b.put_float(t)
	b.put_u16(f.kite_life & 0xFFFF)
	b.put_u8(f.kite_state)
	var has_kite := f.has_kite()
	var flags := 0
	flags |= PULL if f.pull else 0
	flags |= REEL if f.reel else 0
	flags |= RATCHET if f.ratchet_engaged else 0
	flags |= HELPER if f.helper.visible else 0
	flags |= PACKING if f.packing else 0
	flags |= CONTROLS if f.controls_enabled else 0
	flags |= LAUNCHING if f.is_launching() else 0
	flags |= NOSEDIVE if has_kite and f.kite.nosedive else 0
	flags |= HAS_LINE if is_instance_valid(f.line) and f.line.is_fighting() else 0
	b.put_u16(flags)
	b.put_8(clampi(roundi(f.steer * 127.0), -127, 127))
	var xf := f.kite.global_transform.orthonormalized() if has_kite else Transform3D.IDENTITY
	_put_vec(b, xf.origin)
	var q := xf.basis.get_rotation_quaternion()
	for c: float in [q.x, q.y, q.z, q.w]:
		b.put_16(clampi(roundi(c * 32767.0), -32767, 32767))
	_put_vec(b, f.kite.linear_velocity if has_kite and not f.kite.held else Vector3.ZERO)
	b.put_float(f.line_length)
	b.put_float(f.line_rate)
	b.put_float(f.tension)
	b.put_u8(_unit_byte(f.line.health if f.has_line() else 0.0))
	b.put_u8(_unit_byte(f.lift_amount()))
	b.put_u8(_unit_byte(f.kite.pack_shrink if has_kite else 1.0))
	var h := f.helper.global_transform
	_put_vec(b, h.origin)
	var yaw := h.basis.get_euler().y
	b.put_16(clampi(roundi(wrapf(yaw, -PI, PI) / PI * 32767.0), -32767, 32767))
	return b.data_array


## A STATE as a Dictionary (see Flyer.mirror for the keys), or empty if it isn't one.
static func decode_state(data: PackedByteArray) -> Dictionary:
	if data.size() < STATE_SIZE:
		return {}
	var b := StreamPeerBuffer.new()
	b.data_array = data
	if b.get_u8() != VERSION:
		return {}
	var s := {}
	s["t"] = b.get_float()
	s["life"] = b.get_u16()
	s["state"] = b.get_u8()
	var flags := b.get_u16()
	s["pull"] = flags & PULL != 0
	s["reel"] = flags & REEL != 0
	s["ratchet"] = flags & RATCHET != 0
	s["helper"] = flags & HELPER != 0
	s["packing"] = flags & PACKING != 0
	s["controls"] = flags & CONTROLS != 0
	s["launching"] = flags & LAUNCHING != 0
	s["nosedive"] = flags & NOSEDIVE != 0
	s["has_line"] = flags & HAS_LINE != 0
	s["steer"] = b.get_8() / 127.0
	s["pos"] = _get_vec(b)
	var q := Quaternion(b.get_16() / 32767.0, b.get_16() / 32767.0, b.get_16() / 32767.0, b.get_16() / 32767.0)
	s["rot"] = q.normalized() if q.length_squared() > 1e-6 else Quaternion.IDENTITY
	s["vel"] = _get_vec(b)
	s["line_length"] = b.get_float()
	s["line_rate"] = b.get_float()
	s["tension"] = b.get_float()
	s["health"] = b.get_u8() / 255.0
	s["lift"] = b.get_u8() / 255.0
	s["shrink"] = b.get_u8() / 255.0
	s["helper_pos"] = _get_vec(b)
	s["helper_yaw"] = b.get_16() / 32767.0 * PI
	return s


static func encode_line(line: KiteLine, t: float, life: int) -> PackedByteArray:
	var pts := line.sample_points(LINE_POINTS)
	var b := StreamPeerBuffer.new()
	b.put_u8(VERSION)
	b.put_float(t)
	b.put_u16(life & 0xFFFF)
	b.put_u8(pts.size())
	for p in pts:
		_put_vec(b, p)
	return b.data_array


## A LINE as {"t", "life", "points"}, or empty if it isn't one.
static func decode_line(data: PackedByteArray) -> Dictionary:
	if data.size() < 8:
		return {}
	var b := StreamPeerBuffer.new()
	b.data_array = data
	if b.get_u8() != VERSION:
		return {}
	var t := b.get_float()
	var life := b.get_u16()
	var n := b.get_u8()
	if data.size() < 8 + n * 12 or n < 2:
		return {}
	var pts := PackedVector3Array()
	for i in n:
		pts.append(_get_vec(b))
	return {"t": t, "life": life, "points": pts}


## The helper's transform from a decoded STATE.
static func helper_transform(s: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(s["helper_yaw"])), s["helper_pos"])


static func _put_vec(b: StreamPeerBuffer, v: Vector3) -> void:
	b.put_float(v.x)
	b.put_float(v.y)
	b.put_float(v.z)


static func _get_vec(b: StreamPeerBuffer) -> Vector3:
	return Vector3(b.get_float(), b.get_float(), b.get_float())


static func _unit_byte(v: float) -> int:
	return roundi(clampf(v, 0.0, 1.0) * 255.0)
