shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_disabled;

uniform vec4 albedo_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white;
uniform float use_texture : hint_range(0.0, 1.0) = 0.0;

// Lighting ramp is multiplied onto ALBEDO, so values close to white give
// a near-neutral shading that preserves the original colors. Tweak these
// to add a stylized cool-shadow / warm-light shift if desired.
uniform vec4 shadow_color : source_color = vec4(0.55, 0.55, 0.60, 1.0);
uniform vec4 mid_color    : source_color = vec4(0.82, 0.82, 0.84, 1.0);
uniform vec4 lit_color    : source_color = vec4(1.00, 1.00, 1.00, 1.0);
uniform float shadow_threshold : hint_range(0.0, 1.0) = 0.30;
uniform float lit_threshold    : hint_range(0.0, 1.0) = 0.65;
uniform float band_softness    : hint_range(0.0, 0.2) = 0.025;

uniform float rim_strength : hint_range(0.0, 2.0) = 0.7;
uniform float rim_power    : hint_range(0.5, 8.0) = 3.0;
uniform vec4  rim_color    : source_color = vec4(1.0, 0.92, 0.78, 1.0);

uniform float damage_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4  damage_color : source_color = vec4(1.0, 0.25, 0.25, 1.0);

void fragment() {
    vec4 tex = texture(albedo_texture, UV);
    vec3 base = mix(albedo_tint.rgb, albedo_tint.rgb * tex.rgb, use_texture);
    base = mix(base, damage_color.rgb, damage_flash);
    ALBEDO = base;
    METALLIC = 0.0;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
}

void light() {
    float ndl = dot(normalize(NORMAL), normalize(LIGHT));
    float lit_factor = smoothstep(lit_threshold - band_softness, lit_threshold + band_softness, ndl);
    float mid_factor = smoothstep(shadow_threshold - band_softness, shadow_threshold + band_softness, ndl);
    vec3 ramp = mix(shadow_color.rgb, mid_color.rgb, mid_factor);
    ramp = mix(ramp, lit_color.rgb, lit_factor);

    float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power) * rim_strength * lit_factor;

    DIFFUSE_LIGHT += ALBEDO * ramp * LIGHT_COLOR.rgb * ATTENUATION;
    DIFFUSE_LIGHT += rim_color.rgb * rim * LIGHT_COLOR.rgb * ATTENUATION;
}
