shader_type canvas_item;
render_mode unshaded;

uniform sampler2D cavern : filter_nearest, repeat_enable;
uniform vec2 scroll;
uniform float seconds;
uniform vec3 tone;

float streak(float x, float y, float t) {
    return sin(0.15*x + 0.47*y + t*2.5) + sin(0.066*x - 1.7*y - t*1.7);
}

void fragment() {
    vec2 pixel = floor(UV / SCREEN_PIXEL_SIZE);
    vec2 p = pixel + floor(scroll);
    float shore = 147.0;
    bool water = p.y >= shore;
    float ripples = streak(p.x,p.y,seconds);
    vec2 uv = p;
    if (water) {
        float d = p.y-shore;
        uv.y = shore - d*1.2 + floor(ripples*2.0);
        uv.x += floor(ripples*(1.6+d*.10));
    }
    // Stretch the ceiling up to the new roof. Keep water anchored at the shore.
    uv.y = floor(max(0.0, shore - (shore - uv.y)*0.59));
    vec3 col = texture(cavern, (uv+0.5)/vec2(600.0,240.0)).rgb;
    col *= smoothstep(-172.0,-75.0,p.y)*0.85+0.15;
    float beam = 0.5+0.5*sin(uv.x*.090+uv.y*.042+seconds*.57);
    col += vec3(.037,.115,.105)*pow(beam,6.0)*smoothstep(.15,.6,col.g);
    if (water) {
        col=mix(col,vec3(.018,.14,.23),.52);
        col+=vec3(.11,.51,.52)*smoothstep(1.40,1.99,ripples);
        if (p.y==shore) {col+=vec3(.05,.32,.31);}
    } else {
        // Waterfall motion follows the bright mineral channels of the atlas.
        float stream=step(.42,col.g)*step(.08,col.b-col.r)*step(76.0,uv.y);
        col+=stream*vec3(.13,.24,.21)*step(.84,sin(uv.y*.37-seconds*6.0+floor(uv.x*.36)*21.0));
    }
    COLOR=vec4(col*tone,1.0);
}
