shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float scanlines = 0.0;
uniform float split = 0.0;
uniform float pulse = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 from_center = uv - vec2(0.5);
	vec2 warped = uv + from_center * dot(from_center, from_center) * pulse * 0.018;
	vec3 scene = texture(screen_tex, warped).rgb;
	if (split > 0.001) {
		vec2 shift = vec2(split * 0.003, 0.0);
		scene.r = texture(screen_tex, warped + shift).r;
		scene.b = texture(screen_tex, warped - shift).b;
	}
	float vignette = smoothstep(0.20, 0.60, length(from_center));
	float scan = 0.5 + 0.5 * cos(FRAGCOORD.y * 3.14159);
	COLOR = vec4(scene * (1.0 - vignette * 0.23 - scan * scanlines), 1.0);
}
