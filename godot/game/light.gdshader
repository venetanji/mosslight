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
    // A shared cool bounce ties the darkest inks together. Retain hue
    // separation in the brighter regional palettes and the player's halo.
    float value=dot(scene,vec3(.213,.715,.072));
    float shade=1.0-smoothstep(.05,.42,value);
    vec3 base=mix(scene,vec3(value),.08*shade);
    base+=vec3(.010,.017,.024)*shade*smoothstep(.01,.11,value);
    vec3 lit=base*(.97-.23*edge);
    lit+=vec3(.22,.29,.26)*player*(base+.13+flash*.18);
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
    lit+=min(local,vec3(.56))*(base+.12);
    // Roll off the peak channel and scale all three together. Overlapping
    // torches and spells keep their color instead of clipping to white.
    float peak=max(lit.r,max(lit.g,lit.b));
    float over=max(0.0,peak-.80);
    lit*=(peak-over+over/(1.0+5.0*over))/max(.0001,peak);
    // Keep the hand-lettered interface and timing cues at full contrast.
    float mask=smoothstep(40.0,70.0,p.y)*(1.0-smoothstep(0.89,1.0,UV.y));
    COLOR=vec4(mix(scene,lit,mask),1.0);
}
