shader_type canvas_item;
render_mode unshaded;

uniform bool writing_depth = false;
uniform sampler2D scenery_depth : filter_nearest, repeat_disable;
varying flat vec3 pose;

void vertex() {
    pose = COLOR.rgb;
    // Only body sprites carry a depth tag. Leave the HUD and effects alone.
    if (writing_depth || pose.r >= 4.0) {
        COLOR = vec4(1.0);
    }
}

void fragment() {
    if (writing_depth) {
        // Ignore empty texels, shadows and soft fringes. Preserve gaps between leaves.
        if (COLOR.a < 0.5) { discard; }
        COLOR = vec4(pose, 1.0);
    } else if (pose.r >= 4.0) {
        vec2 depth = round(texture(scenery_depth, SCREEN_UV).rg * 255.0);
        if (depth.x * 256.0 + depth.y > pose.g) {
            vec3 ink = pose.r == 4.0 ? vec3(0.12, 0.64, 0.50) : vec3(0.87, 0.35, 0.28);
            COLOR = vec4(ink, step(0.5, COLOR.a) * 0.58);
        } else {
            COLOR.rgb *= pose.b;
        }
    }
}
