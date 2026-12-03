shader_type canvas_item;
render_mode unshaded;

uniform sampler2D pose_mask : filter_nearest, repeat_disable;
uniform bool hands_only = false;
uniform bool combat_grip = false;
uniform bool erase_active = true;
uniform bool skill_tint_active = false;
uniform vec3 skill_tint_color = vec3(1.0);
uniform int armor_tier = 0;
uniform vec2 hand_uv;
uniform vec2 other_hand_uv;
uniform vec2 hand_radius;

vec3 apply_armor_tint(vec3 rgb, int tier) {
	float r = rgb.r;
	float g = rgb.g;
	float b = rgb.b;
	float mx = max(max(r, g), b);
	float mn = min(min(r, g), b);
	float sat = mx - mn;
	float lum = dot(rgb, vec3(0.299, 0.587, 0.114));

	// Navy tunic & sleeves (B dominates R, mid-dark value, clearly distinct from hair/skin/trousers)
	float robe = clamp((b - r - 0.025) * 22.0, 0.0, 1.0)
		* clamp((0.68 - mx) * 7.0, 0.0, 1.0)
		* clamp((sat - 0.035) * 18.0, 0.0, 1.0)
		* clamp((lum - 0.07) * 10.0, 0.0, 1.0);

	// Protect warm skin highlights just in case
	float skin = clamp((r - 0.56) * 8.0, 0.0, 1.0)
		* clamp((r - g) * 10.0, 0.0, 1.0)
		* clamp((lum - 0.44) * 5.0, 0.0, 1.0);
	robe *= (1.0 - skin);

	if (robe <= 0.001) {
		return rgb;
	}

	float t = clamp((lum - 0.09) / 0.30, 0.0, 1.25);
	float curve = mix(t, t * t * 1.15, 0.35);
	vec3 metal = rgb;
	if (tier == 1) {
		// Copper armor: rich burnished bronze-copper plates
		vec3 dark = vec3(0.32, 0.13, 0.07);
		vec3 mid = vec3(0.84, 0.42, 0.21);
		vec3 hi = vec3(1.00, 0.76, 0.48);
		metal = curve < 0.55
			? mix(dark, mid, curve / 0.55)
			: mix(mid, hi, clamp((curve - 0.55) / 0.65, 0.0, 1.0));
	} else if (tier == 2) {
		// Silver armor: crisp cold steel-silver plates
		vec3 dark = vec3(0.24, 0.32, 0.38);
		vec3 mid = vec3(0.70, 0.79, 0.86);
		vec3 hi = vec3(0.97, 0.99, 1.00);
		metal = curve < 0.52
			? mix(dark, mid, curve / 0.52)
			: mix(mid, hi, clamp((curve - 0.52) / 0.60, 0.0, 1.0));
	} else if (tier == 3) {
		// Gold armor: bright imperial gilded armor plates
		vec3 dark = vec3(0.42, 0.23, 0.05);
		vec3 mid = vec3(0.95, 0.68, 0.16);
		vec3 hi = vec3(1.00, 0.95, 0.62);
		metal = curve < 0.50
			? mix(dark, mid, curve / 0.50)
			: mix(mid, hi, clamp((curve - 0.50) / 0.62, 0.0, 1.0));
	}
	return mix(rgb, clamp(metal, vec3(0.0), vec3(1.0)), robe);
}

void fragment() {
	vec4 pixel = COLOR;
	if (armor_tier > 0 && !combat_grip && !hands_only) {
		pixel.rgb = apply_armor_tint(pixel.rgb, armor_tier);
	}
	if (skill_tint_active && !combat_grip && !hands_only) {
		float tint_mask = texture(pose_mask, UV).b;
		if (tint_mask > 0.5) {
			float lum = dot(pixel.rgb, vec3(0.299, 0.587, 0.114));
			float weight = smoothstep(0.08, 0.28, lum);
			vec3 target = clamp(skill_tint_color * mix(0.48, 1.06, lum), vec3(0.0), vec3(1.0));
			pixel.rgb = mix(pixel.rgb, target, weight * tint_mask);
		}
	}
	if (combat_grip) {
		float hand = length((UV - hand_uv) / hand_radius);
		float other = length((UV - other_hand_uv) / hand_radius);
		pixel.a *= 1.0 - smoothstep(0.78, 1.07, min(hand, other));
	} else if (hands_only || erase_active) {
		vec2 mask = texture(pose_mask, UV).rg;
		pixel.a *= hands_only ? mask.g : (1.0 - mask.r);
	}
	COLOR = pixel;
}
