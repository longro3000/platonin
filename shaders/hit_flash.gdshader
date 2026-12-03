// ABOUTME: Canvas shader that blends a sprite toward a flat color, used for the white flash on hit.
// ABOUTME: Drive the `flash` uniform from 0 (normal) to 1 (solid flash color); alpha is preserved.
shader_type canvas_item;

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(mix(base.rgb, flash_color.rgb, flash), base.a);
}
