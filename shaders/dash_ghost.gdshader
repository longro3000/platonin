// ABOUTME: Canvas shader that draws a sprite as a flat-colored silhouette, used for Hopmaru's dash shadows and blur.
// ABOUTME: The shape comes from the texture's alpha; the color from `tint`, faded further by the node's modulate.
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(0.2, 0.25, 0.55, 0.7);

void fragment() {
	float shape = texture(TEXTURE, UV).a;
	COLOR = vec4(tint.rgb, shape * tint.a * COLOR.a);
}
