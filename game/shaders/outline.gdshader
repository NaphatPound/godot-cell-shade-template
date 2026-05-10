shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;

uniform vec4  outline_color : source_color = vec4(0.04, 0.04, 0.05, 1.0);
uniform float outline_thickness : hint_range(0.0, 0.1) = 0.012;

void vertex() {
    vec3 normal_view = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
    vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
    view_pos.xyz += normal_view * outline_thickness;
    POSITION = PROJECTION_MATRIX * view_pos;
}

void fragment() {
    ALBEDO = outline_color.rgb;
}
