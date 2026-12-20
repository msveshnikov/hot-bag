// Tripo couriers: recolour the jacket in the garage colour.
// mask_tex (chr_<model>_mask.png, made by blender/scripts/build_tripo_chars.py):
//   R = jacket pixel, G = its brightness relative to the jacket median x0.8 (keeps folds and shading).
shader_type spatial;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(0.13, 0.72, 0.69, 1.0);
uniform float roughness = 0.75;

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	vec2 mk = texture(mask_tex, UV).rg;
	float shade = pow(clamp(mk.g / 0.8, 0.0, 1.25), 2.2);
	ALBEDO = mix(base, tint.rgb * shade, mk.r);
	ROUGHNESS = roughness;
}
