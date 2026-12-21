// How far a festival's far kite has drifted: x to the side, y up, in metres. The same for the
// kite and the top of its string. `data`: x phase 0..1, w how far it swings.
vec2 festival_bob(vec4 data, float time) {
	float p = data.x * 6.2832;
	float speed = 0.35 + 0.3 * fract(data.x * 7.0);
	return vec2(sin(time * speed + p) + 0.4 * sin(time * speed * 2.3 + p * 3.0),
		0.6 * sin(time * speed * 1.4 + p * 2.0)) * data.w;
}
