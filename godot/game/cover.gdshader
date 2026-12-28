shader_type canvas_item;
render_mode unshaded;

uniform bool writing_depth = false;
uniform sampler2D scenery_depth : filter_nearest, repeat_disable;
varying flat vec4 pose;

void vertex() {
    pose = COLOR;
    if (writing_depth || pose.r >= 4.0) {
        COLOR = vec4(1.0);
    }
}

// Blend coverage and ink separately to avoid dark outlines at moving edges.
vec4 between(vec4 a, vec4 b, float t) {
    float alpha = mix(a.a,b.a,t);
    vec3 ink = mix(a.rgb*a.a,b.rgb*b.a,t);
    return vec4(ink/max(.0001,alpha),alpha);
}

void fragment() {
    if (writing_depth) {
        if (COLOR.a < 0.5) { discard; }
        COLOR = vec4(pose.rgb,1.0);
    } else if (pose.r >= 4.0) {
        // 4 player, 5 masked enemy, 6 unmasked enemy, 8 + width scenery.
        bool prop = pose.r >= 8.0;
        float t = fract(pose.r);
        if (t > 0.0) {
            vec2 step_uv = prop ? (floor(pose.r)-8.0)*TEXTURE_PIXEL_SIZE : 1.0/vec2(24.0,20.0);
            vec2 next_uv = UV+vec2(step_uv.x,0.0);
            if (next_uv.x >= 1.0) { next_uv += vec2(-1.0,step_uv.y); }
            COLOR = between(COLOR,texture(TEXTURE,next_uv),t);
        }
        if (prop) {
            COLOR.rgb *= pose.gba;
        } else {
            COLOR.a *= pose.a;
            if (pose.b < 0.0) {
                float light = max(COLOR.r, max(COLOR.g, COLOR.b));
                vec3 shade = mix(vec3(0.44, 0.15, 0.85), vec3(1.0, 0.61, 1.0), smoothstep(0.4, 0.95, light));
                COLOR.rgb = mix(COLOR.rgb, light * shade, 0.83);
            }
            COLOR.rgb *= abs(pose.b);
            if (pose.r < 6.0) {
                vec2 depth = round(texture(scenery_depth, SCREEN_UV).rg * 255.0);
                if (depth.x * 256.0 + depth.y > pose.g) {
                    vec3 ink = pose.r < 5.0 ? vec3(0.12, 0.64, 0.50) : vec3(0.87, 0.35, 0.28);
                    COLOR = vec4(ink, step(0.5, COLOR.a) * 0.58);
                }
            }
        }
    }
}
