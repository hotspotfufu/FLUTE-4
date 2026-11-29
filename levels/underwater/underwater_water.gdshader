// FLUTTE — underwater background motion.
// Put this on the Sprite2D / TextureRect that shows underwater_bg.png.
// Adds: wobbling water, rippling + shimmering surface, drifting light rays, moving caustics on the sand.
shader_type canvas_item;

uniform float surface_start : hint_range(0.0, 1.0) = 0.12; // where the water surface begins (above it = islands and sky, left still)
uniform float surface_end : hint_range(0.0, 1.0) = 0.26;   // where the water surface band ends (0 = top of image)
uniform float sand_start  : hint_range(0.0, 1.0) = 0.78;   // where the sand begins
uniform float wobble      : hint_range(0.0, 0.01) = 0.0012;
uniform float surface_wave: hint_range(0.0, 0.02) = 0.004;
uniform float ray_strength: hint_range(0.0, 1.0) = 0.16;
uniform float caustic_strength : hint_range(0.0, 1.0) = 0.20;
uniform vec2  ray_origin = vec2(0.5, -0.3);
uniform float speed = 1.0;

float caustic(vec2 p, float t) {
	vec2 q = p * vec2(18.0, 40.0);
	float c = sin(q.x + t * 1.3 + sin(q.y * 0.7 + t));
	c += sin(q.y * 0.9 - t * 1.1 + sin(q.x * 0.6 - t * 0.7));
	c += sin((q.x + q.y) * 0.6 + t * 0.9);
	c /= 3.0;
	return pow(1.0 - abs(c), 6.0);
}

void fragment() {
	float t = TIME * speed;
	vec2 uv = UV;

	// stronger ripples on the water surface band
	float surf = smoothstep(surface_start - 0.01, surface_start + 0.02, UV.y) * (1.0 - smoothstep(surface_end - 0.05, surface_end + 0.02, UV.y));
	float underwater = smoothstep(surface_start - 0.01, surface_start + 0.02, UV.y);
	uv.x += sin(UV.y * 120.0 + t * 3.0) * surface_wave * surf;
	uv.y += sin(UV.x * 60.0 + t * 2.2) * surface_wave * 0.5 * surf;

	// everything under the water sways gently
	uv.x += sin(UV.y * 40.0 + t * 1.5) * wobble * underwater;
	uv.y += sin(UV.x * 30.0 + t * 1.2) * wobble * 0.6 * underwater;

	vec4 col = texture(TEXTURE, uv);

	// sparkle on the surface
	float shimmer = pow(max(0.0, sin(UV.x * 140.0 + t * 4.0) * sin(UV.y * 90.0 - t * 3.0)), 8.0);
	col.rgb += vec3(0.6, 0.9, 1.0) * shimmer * 0.35 * surf;

	// slowly drifting light rays
	vec2 d = UV - ray_origin;
	float ang = atan(d.x, d.y);
	float rays = pow(max(0.0, sin(ang * 22.0 + t * 0.35) * sin(ang * 13.0 - t * 0.22)), 3.0);
	float band = smoothstep(surface_end - 0.03, surface_end + 0.08, UV.y) * (1.0 - smoothstep(0.55, 0.95, UV.y));
	col.rgb += vec3(0.55, 0.85, 1.0) * rays * band * ray_strength;

	// moving light pattern on the sand
	float sand = smoothstep(sand_start - 0.04, sand_start + 0.04, UV.y);
	col.rgb += vec3(1.0, 0.95, 0.75) * caustic(UV * vec2(3.0, 1.0), t) * sand * caustic_strength;

	COLOR = col;
}
