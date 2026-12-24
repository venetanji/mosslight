shader_type canvas_item;
render_mode unshaded;

uniform vec2 view_size;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 source;
uniform int light_count;
uniform vec4 sources[4]; // xy, radius, strength
uniform vec4 colors[4];
uniform vec4 bounds[4]; // left, up, right, down in world pixels
uniform float seconds;
uniform float flash;

float falloff(vec2 p, vec2 center, float radius) {
    float r=max(0.0,1.0-length(p-center)/radius);
    return r*r;
}

void fragment() {
    // Lights use cave coordinates at every backing resolution.
    vec2 p=floor(UV*view_size);
    vec3 scene=textureLod(screen_tex,SCREEN_UV,0.0).rgb;
    float player=falloff(p,source,92.0+4.0*sin(seconds*2.6)+flash*26.0);
    float edge=smoothstep(.26,.7,length(UV-.5));
    float intensity=.94-.33*edge;
    vec3 lit=scene*intensity;
    lit+=vec3(.19,.35,.25)*player*(scene+.16+flash*.22);
    vec3 local = vec3(0.0);
    for (int i=0; i<4; i++) {
        if (i>=light_count) { break; }
        vec4 lamp=sources[i];
        vec2 delta=p-lamp.xy;
        vec4 dist=bounds[i]+vec4(delta,-delta);
        float wall=min(min(dist.x,dist.y),min(dist.z,dist.w));
        float spill=smoothstep(-7.0,2.0,wall);
        local+=colors[i].rgb*falloff(p,lamp.xy,lamp.z)*lamp.w*spill;
    }
    lit+=min(local,vec3(.64))*(scene+.14);
    // Keep the hand-lettered interface and timing cues at full contrast.
    float mask=smoothstep(40.0,70.0,p.y)*(1.0-smoothstep(0.89,1.0,UV.y));
    COLOR=vec4(mix(scene,lit,mask),1.0);
}
