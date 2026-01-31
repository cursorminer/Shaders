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

float sdThickenedLine(vec2 uv, vec4 l, vec2 r)
{
    float d = sdLine(uv, l.xy-r, l.zw-r);
    d = min(d, sdLine(uv, l.xy+r, l.zw+r));
    return d;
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

    vec4 lineLower = vec4(s*4.0, h*0.0, s*8.0, h*8.0);
    vec4 lineUpper = vec4(s*1.5, h*4.0, s*8.0, h*4.0);

    float thick = 0.5;
    float d = sdThickenedLine(gv, lineUpper, vec2(0.0, h*thick));
    if (sdLine(gv, lineUpper.xy, lineUpper.zw) > h*thick)
    {
        d = min(d, sdThickenedLine(gv, lineLower, vec2(s*thick, 0.0)));
    }

    // Time varying pixel color
    vec3 col = vec3(smoothstep(0.0, 0.002, d));

    // Output to screen
    fragColor = vec4(col,1.0);
}