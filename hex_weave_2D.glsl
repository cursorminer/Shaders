#define RT3 1.7320508075688772
#define RT3_2 0.8660254037844386

const float s = 0.02;
const float h = s*RT3_2;

const vec2 t = vec2(1.0, RT3);

float sdLine(vec2 p, vec2 a, vec2 b)
{
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h);
}


// Thanks to art of code https://www.youtube.com/watch?v=VmrIDyYiJBA
float hexDist(vec2 p)
{
    p = abs(p);
    return max(dot(p, normalize(vec2(1.0, RT3))), p.x);
}

vec2 hexify(vec2 p)
{
    float a = atan(p.y, p.x);
    float r = length(p);
    float a_mod = mod(a, 3.14159265 / 3.0);
    return vec2(cos(a_mod), sin(a_mod)) * r;
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    // Normalized pixel coordinates (from 0 to 1)
    vec2 uv = fragCoord/iResolution.xy;
    // Center the coordinates around (0,0)
    uv = uv * 2.0 - 1.0;
    uv.x *= iResolution.x / iResolution.y;

    // scale
    uv /= s*16.0;

    vec2 t_2 = t*.5;
    vec2 uva = mod(uv,t)-t_2;
    vec2 uvb = mod(uv-t_2,t)-t_2;

    vec2 gv;
    if (length(uva) < length(uvb))
        gv = uva;
    else
        gv = uvb;


    gv = hexify(gv);
    gv *= s*16.0;

    float d = sdLine(gv, vec2(s*3.0, 0.0), vec2(s*4.5, h*3.0));
    d = min(d, sdLine(gv, vec2(s*5.0, 0.0), vec2(s*6.5, h*3.0)));

    d = min(d, sdLine(gv, vec2(s*1.5, h*3.0), vec2(s*8.0, h*3.0)));
    d = min(d, sdLine(gv, vec2(s*2.5, h*5.0), vec2(s*8.0, h*5.0)));
    
    d = min(d, sdLine(gv, vec2(s*5.5, h*5.0), vec2(s*7.0, h*8.0)));
    d = min(d, sdLine(gv, vec2(s*7.5, h*5.0), vec2(s*8.0, h*6.0)));

    // Time varying pixel color
    vec3 col = vec3(smoothstep(0.0, 0.002, d));

    // Output to screen
    fragColor = vec4(col,1.0);
}