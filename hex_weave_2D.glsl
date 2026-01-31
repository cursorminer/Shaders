#define RT3 1.7320508075688772
#define RT3_2 0.8660254037844386
#define PI 3.141592653589793

const float s = 0.02;
const float h = s*RT3_2;
const float thick = 1.1;

vec3 colors[] = vec3[](
    vec3(0.8),
    vec3(0.1, 0.1, 0.1),
    vec3(0.5, 0.5, 0.6)
);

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
    float a_mod = mod(a, PI / 3.0);
    return vec2(cos(a_mod), sin(a_mod)) * r;
}

int orientation(vec2 p)
{
    float a = atan(p.y, p.x) + PI;
    float wedge = floor(a / (PI / 3.0));
    return (int(wedge)+3)%6;
}

float sdThickenedLine(vec2 uv, vec4 l, vec2 r)
{
    float dmid = sdLine(uv, l.xy, l.zw);
    float dl = sdLine(uv, l.xy-r, l.zw-r);
    float dr = sdLine(uv, l.xy+r, l.zw+r);
    return min(dmid, min(dl, dr));
}

int shadeSide(vec2 uv, vec4 l, vec2 r)
{
    float dmid = sdLine(uv, l.xy, l.zw);
    float dl = sdLine(uv, l.xy-r, l.zw-r);
    float dr = sdLine(uv, l.xy+r, l.zw+r);
    if (dl < length(r) && dmid < length(r))
        return 1;
    else if (dr < length(r) && dmid < length(r))
        return 0;
    
    return -1;
}

int shadeSideUpper(vec2 uv, vec4 l, float th)
{
    float d = uv.y - l.y;
    if (d > 0.0 && d < th)
        return 0;
    else if (d < 0.0 && -d < th)
        return 1;
    
    return -1;
}

int shadeSideLower(vec2 uv, vec4 l, float th)
{
    float d = uv.x -  (l.x + 1.0/RT3 * uv.y);
    if (d > 0.0 && d < th)
        return 1;
    else if (d < 0.0 && -d < th)
        return 0;

    return -1;
}

int shadeIt(int face, int segment)
{
    if (face == 0)
        return segment / 2;
    else if (face == 1)
        return (segment + 3) / 2 % 3;
    else if (face == 2)
        return ((segment + 1) % 6 ) / 2;
    else if (face == 3)
        return ((segment + 4)/ 2) % 3;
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

    int o = orientation(gv);
    gv = hexify(gv);
    gv *= s*16.0;
    
    const float lineThick = 0.002;
    const float fade = 0.001;

    vec4 lineLower = vec4(s*4.0, h*0.0, s*8.0, h*8.0);
    vec4 lineUpper = vec4(s*1.5, h*4.0, s*8.0, h*4.0);
    
    float d = sdThickenedLine(gv, lineUpper, vec2(0.0, h*thick));
    int faceIndex = shadeSideUpper(gv, lineUpper, h*thick-lineThick);

    if (sdLine(gv, lineUpper.xy, lineUpper.zw) > h*thick)
    {
        d = min(d, sdThickenedLine(gv, lineLower, vec2(s*thick, 0.0)));
        int i = shadeSideLower(gv, lineLower, s*thick);
        faceIndex = i == -1 ? -1 : 2 + i;
    }

    vec3 col = vec3(0.0);
    
    if (faceIndex <= 3)
    {
        bool bg = faceIndex == -1;

        int whichCol = shadeIt(faceIndex, o);

        col += bg ? vec3(0.0, 0.0, 0.0) : vec3(smoothstep(lineThick,lineThick+fade, d)) - colors[whichCol];
    }
    fragColor = vec4(col,1.0);
}