const float RT2 = 1.4142135624;
const float RT2_2 = 0.7071067812;

float circle(in vec2 p, in float r)
{
    return length(p) - r;
}

float square( in vec2 p, in vec2 b )
{
    vec2 d = abs(p)-b;
    return length(max(d,0.0)) + min(max(d.x,d.y),0.0);
}

vec2 rot45ACW(vec2 uv)
{
    return vec2(uv.x + uv.y, uv.x - uv.y) * RT2_2;
}

vec2 rot45CW(vec2 uv)
{
    return vec2(uv.x - uv.y, uv.x + uv.y) * RT2_2;
}

vec2 rot225CW(vec2 uv)
{
    return vec2(-uv.x + uv.y, uv.x + uv.y) * RT2_2;
}

float left_square(vec2 uv, float size)
{
    uv = rot45ACW(uv);
    return square(uv, vec2(size) * RT2_2);
}

vec4 colormap(float distance)
{
    float sign = distance < 0.0 ? 0.0 : 1.0;
    float d = fract(distance * 1.0);
    float red = sign * d;
    float blue = (1.0 - sign) * d;
    float outline_thickness = 0.08;
    float green_outline = 1.0 - smoothstep(0.0, outline_thickness, abs(distance - outline_thickness));
    vec4 c_field = vec4(red, 0.0, blue, 1.0);
    vec4 c_outline = vec4(0.0, green_outline, 0.0, 1.0);
    return c_field + c_outline;
}

float sdSegment( in vec2 p, in vec2 a, in vec2 b )
{
    vec2 pa = p-a, ba = b-a;
    float h = clamp( dot(pa,ba)/dot(ba,ba), 0.0, 1.0 );
    return length( pa - ba*h );
}

// segment from 0,0 to h,h
float sdDiagonalSegment(in vec2 p, in float h)
{
    float alpha = clamp((p.x + p.y) / (2.0 * h), 0.0, 1.0);
    return length(p - alpha * vec2(h, h));
}

//  0,0
//   ______
//   |    /
//   |  /
//   |/
float tri(vec2 p, float h)
{
    float half_h = 0.5 * h;
    // reflect around x = -y so we only need to look at 2 sides
    bool tr = p.x > -p.y;
    p = tr ? p : -p.yx;
    
    if (p.y > 0.5 * h)
    {
        return length(vec2(p.x - clamp(p.x, -half_h, half_h), p.y - half_h));
    }
    else if(p.x > p.y)
    {
        return sdDiagonalSegment(p, half_h);
    }
    else
    {
        float dtop = -length(vec2(p.x - clamp(p.x, -half_h, half_h), p.y - half_h));
        float ddiag = -sdDiagonalSegment(p, half_h);
        return max(dtop, ddiag);
    }

    return 1000.0;
}

float subtract(in float a, in float b)
{
    return max(a, -b);
}

float trap(in vec2 p, in float h)
{
    float d_big = tri(p, h);
    float d_small = tri(p + vec2(0.25 * h, - 0.25 * h), h);
    // hmmm, might cause artefacts
    return subtract(d_big, d_small);
}

// Triangle pointing right
float right_tri(in vec2 p, in float h)
{
    p = rot225CW(p);
    float h_long = h * RT2;
    return tri(p, h_long);
}

float top_tri(in vec2 p, in float h)
{
    p = rot45ACW(p);
    float h_long = h / RT2;
    return tri(p, h_long);
}

float sdParallelogram( in vec2 p, float wi, float he, float sk )
{
    vec2 e = vec2(sk,he);
    p = (p.y<0.0)?-p:p;
    vec2  w = p - e; w.x -= clamp(w.x,-wi,wi);
    vec2  d = vec2(dot(w,w), -w.y);
    float s = p.x*e.y - p.y*e.x;
    p = (s<0.0)?-p:p;
    vec2  v = p - vec2(wi,0); v -= e*clamp(dot(v,e)/dot(e,e),-1.0,1.0);
    d = min( d, vec2(dot(v,v), wi*he-abs(s)));
    return sqrt(d.x)*sign(-d.y);
}

float end_leg(in vec2 p, in float h)
{
    return sdParallelogram(p, 0.5, 1.0, -1.0);
}

float cm_logo(in vec2 uv)
{

    float d1 = left_square(uv - vec2(-5.0, 0.0), 2.0);
    float d2 = trap(uv - vec2(-1.0, 0.0), 4.0);
    float d3 = right_tri(uv - vec2(-1.0, 0.0), 2.0);
    float d4 = tri(uv - vec2(1.0, -1.0), 2.0);
    float d5 = tri(uv - vec2(3.0, -1.0), 2.0);
    float d6 = top_tri(uv - vec2(4.5, 2.0), 5.0);
    float d7 = end_leg(uv - vec2(5.5, -1.0), 1.0);
     
    float d = min(min(min(min(min(min(d1, d2), d3), d4), d5), d6), d7);

    float d_dot1 = circle(uv - vec2(0.0, -0.2), 0.35);
    float d_dot2 = circle(uv - vec2(4.5, 1.0), 0.6);

    // remove the dots
    d = max(d, -d_dot1);
    d = max(d, -d_dot2);
    return d;
}

float repeat_mirror(in float coord, in float repeat_distance)
{
    float pos_floor = floor(coord / repeat_distance);
    int pos_int = int(pos_floor);

    return  pos_int % 2 == 0? repeat_distance * fract(coord) : repeat_distance * (1.0 - fract(coord));
}


void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 uv = fragCoord/iResolution.xy;
    uv = 2.0 * uv - 1.0;
    uv.x *= iResolution.x / iResolution.y;

    if (int(iTime / 9.0) % 2 == 0)
    {
        uv = rot45CW(uv);
    }

    float x_mirror_scale = -0.1 + fract(iTime * 0.2) * 0.4;
    uv.x = repeat_mirror(uv.x, x_mirror_scale);
    float y_mirror_scale = -0.1 + fract(iTime * 0.1) * 0.4;
    uv.y = repeat_mirror(uv.y, y_mirror_scale);

    float average_scale = (x_mirror_scale + y_mirror_scale) * 0.5;

    uv.x += 0.1 * sin(iTime * 0.12);
    uv.y += 0.12 * cos(iTime * 0.14);

    if (int(iTime / 13.0) % 2 == 0)
    {
        uv = rot45CW(uv);
    }
    uv *= 28.0 * sin(iTime * 0.05);

    float d = cm_logo(uv);
    vec4 col_map = colormap(d);

    vec3 col2 = vec3(0.333);
    vec3 col1 = vec3(0.0, 1.0, 1.0);

    float step_len = average_scale;
    vec4 col = vec4(mix(col1, col2, smoothstep(0.0, step_len * 0.04, d)), 1.0);
    
    fragColor = col;   
}