// ABOUTME: The mist: opaque over its rects and feathered out past their edges, with soft-edged circles cut out around
// ABOUTME: Hopmaru and lit lanterns, and slow drifting swirls of lighter mist. Unshaded, so a dark level doesn't dim it.
shader_type canvas_item;
render_mode unshaded;

// Keep in step with Mist.MAX_RECTS and Mist.MAX_HOLES.
const int MAX_RECTS = 32;
const int MAX_HOLES = 64;

// Each rect is (x, y, width, height) and each hole (x, y, radius), in the Mist node's own coordinates.
uniform vec4 rects[MAX_RECTS];
uniform int rect_count = 0;
uniform vec3 holes[MAX_HOLES];
uniform int hole_count = 0;
// Set by the Mist node from its constants.
uniform vec4 mist_color : source_color;
uniform vec4 swirl_color : source_color;
// How far the mist fades out past a rect's edge, and back in past a hole's radius.
uniform float feather;
// How wide the wisping edges fade, from wisp_min to wisp_max times the feather as the swirls change.
uniform float wisp_min;
uniform float wisp_max;
// How fast the swirls drift, in pixels a second, and how big one is, in pixels.
uniform float drift_speed;
uniform float swirl_size = 1.0;

varying vec2 spot;

void vertex() {
	spot = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Smooth value noise, 0 to 1.
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Three layers of noise drifting at different speeds and headings, 0 to 1.
float swirls(vec2 p, float time) {
	float drift = time * drift_speed / swirl_size;
	float n = 0.5 * noise(p + vec2(drift, 0.3 * drift));
	n += 0.3 * noise(p * 2.1 + vec2(-0.7 * drift, 0.5 * drift) + 17.0);
	n += 0.2 * noise(p * 4.3 + vec2(1.3 * drift, -0.4 * drift) + 41.0);
	return n;
}

void fragment() {
	float n = swirls(spot / swirl_size, TIME);
	// The edges wisp: how far they fade changes with the swirls, but the mist stays whole over its rects and wholly
	// clear out to each hole's radius. The same formulas as MistRules.cover and MistRules.hole_cover.
	float edge = feather * mix(wisp_min, wisp_max, n);
	float cover = 0.0;
	for (int i = 0; i < rect_count; i++) {
		vec4 rect = rects[i];
		vec2 outside = max(max(rect.xy - spot, spot - (rect.xy + rect.zw)), vec2(0.0));
		cover = max(cover, 1.0 - smoothstep(0.0, edge, length(outside)));
	}
	float left = 1.0;
	for (int i = 0; i < hole_count; i++) {
		vec3 hole = holes[i];
		left = min(left, smoothstep(hole.z, hole.z + edge, distance(spot, hole.xy)));
	}
	COLOR = vec4(mix(mist_color.rgb, swirl_color.rgb, n), mist_color.a * cover * left);
}
