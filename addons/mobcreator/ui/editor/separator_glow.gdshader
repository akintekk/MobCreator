shader_type canvas_item;

uniform vec4 base_color : source_color = vec4(0.35, 0.40, 0.50, 1.0);
uniform vec4 glow_color : source_color = vec4(0.75, 0.90, 1.00, 1.0);
uniform float glow_pos : hint_range(-0.5, 1.5) = -0.25; // 0.0 = left edge, 1.0 = right edge
uniform float glow_width : hint_range(0.02, 0.8) = 0.22;
uniform float glow_strength : hint_range(0.0, 2.5) = 0.85;
uniform float glow_active : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	// Smooth Gaussian-like falloff along X (UV.x)
	float dist = abs(UV.x - glow_pos);
	float band = exp(-(dist * dist) / max(0.0001, 2.0 * glow_width * glow_width));
	band = clamp(band, 0.0, 1.0) * glow_active;

	vec3 mixed_rgb = mix(base_color.rgb, glow_color.rgb, band * clamp(glow_strength, 0.0, 1.0));
	// Optional HDR boost for WorldEnvironment glow
	mixed_rgb += glow_color.rgb * band * max(0.0, glow_strength - 1.0);

	COLOR = vec4(mixed_rgb, base_color.a);
}