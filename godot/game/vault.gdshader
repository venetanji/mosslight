shader_type canvas_item;
render_mode unshaded;

uniform vec2 view_size;

uniform sampler2D cavern : filter_linear, repeat_disable;
uniform vec2 scroll;
uniform float seconds;
uniform vec2 panel_origin;
uniform vec2 panel_size;
uniform float pan_scale;
uniform bool spring;
uniform bool outside;
uniform sampler2D grottoes : filter_nearest, repeat_disable;
uniform vec2 rock_origin;
uniform vec2 rock_panel;
uniform vec4 bounce;

// Wide and tall playfields may extend beyond a single atlas cell.
vec2 reflect_cell(vec2 p, vec2 size) {
    return clamp(size - abs(mod(p,2.0*size) - size),vec2(.5),size-.5);
}

// Filter only the distant artwork, leaving a half texel at every atlas seam.
vec3 landscape(vec2 p) {
    vec2 uv = panel_origin + reflect_cell(p,panel_size);
    return texture(cavern,uv/vec2(textureSize(cavern,0))).rgb;
}

float streak(float x, float y, float t) {
    return sin(0.15*x + 0.47*y + t*2.5) + sin(0.066*x - 1.7*y - t*1.7);
}

vec3 dewfall(vec2 pixel) {
    vec2 p = vec2(pixel.x * pan_scale, pixel.y) + floor(scroll);
    float shore = 147.0;
    bool water = p.y >= shore;
    float ripples = streak(p.x,p.y,seconds);
    vec2 uv = p;
    if (water) {
        float d = p.y-shore;
        uv.y = shore - d*1.2 + floor(ripples*2.0);
        uv.x += floor(ripples*(1.6+d*.10));
    }
    // The spring is the first 512x288 illustration. Mirror above its
    // waterline and contain even the widest ripples inside this cell.
    uv.y = 222.0 - (shore - uv.y)*0.91;
    uv.y = min(uv.y,221.0);
    vec3 col = landscape(uv);
    float channel=smoothstep(.36,.61,col.g)*smoothstep(.07,.20,col.b-col.r);
    col *= smoothstep(-172.0,-75.0,p.y)*0.85+0.15;
    float beam = 0.5+0.5*sin(uv.x*.090+uv.y*.042+seconds*.57);
    col += vec3(.037,.115,.105)*pow(beam,6.0)*smoothstep(.15,.6,col.g);
    if (water) {
        col=mix(col,vec3(.018,.14,.23),.52);
        col+=vec3(.11,.51,.52)*smoothstep(1.40,1.99,ripples);
        if (p.y<shore+1.0) {col+=vec3(.05,.32,.31);}
    } else {
        // Waterfall motion follows the bright mineral channels of the atlas.
        float stream=channel*smoothstep(109.0,130.0,uv.y);
        float flow=sin(uv.y*.24-seconds*5.3+sin(floor(uv.x*.4)*.81)*2.2);
        col+=stream*vec3(.09,.18,.17)*smoothstep(-.45,.98,flow);
    }
    return col;
}

void fragment() {
    vec2 pixel = floor(UV * view_size) + .5;
    vec3 col = spring ? dewfall(pixel) : landscape(pixel * pan_scale + scroll);
    float value = dot(col,vec3(.25,.6,.15));
    // Keep the regional hue while rolling off bright features behind the player.
    vec3 haze = vec3(.025,.042,.085);
    vec3 distant = mix(vec3(value),col,.73) * vec3(.57,.64,.69);
    vec3 background = haze + distant / (1.0 + 1.2 * value);
    if (outside) {
        // White is open air. Lower values encode reflected light on the rock.
        vec2 sample_at = rock_panel + reflect_cell(pixel+rock_origin-rock_panel, vec2(896.,480.));
        float rock = texture(grottoes,sample_at/vec2(textureSize(grottoes,0))).r;
        vec3 stone = vec3(.026,.043,.09) + rock*(vec3(.115,.18,.27) + .19*bounce.rgb);
        background = rock < .75 ? stone : background + vec3(.023,.038,.05);
    }
    COLOR = vec4(background,1.0);
}
