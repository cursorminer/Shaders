const float param_corner_radius = 0.1;

const float PI_1_2 = 1.57079632679;
const float IRT3 = 0.5773502691896258;

vec3 colors[3] = vec3[3](vec3(0.0), vec3(1.0), vec3(1.0, 0.0, 0.0));

float smin( float a, float b, float k )
{
    k *= 1.0/(1.0-sqrt(0.5));
    float h = max( k-abs(a-b), 0.0 )/k;
    return min(a,b) - k*0.5*(1.0+h-sqrt(1.0-h*(h-2.0)));
}

float grid_sdf(vec2 p, vec2 scale, vec2 movement)
{
    vec2 g = abs(fract(p * scale + movement)) * scale;
    return smin(g.x, g.y, param_corner_radius);
}

ivec3 tile_coord(vec3 uv_rhom)
{
    return ivec3(int(floor(uv_rhom.x)),int(floor(uv_rhom.y)),int(floor(uv_rhom.z)));
}

// TODO this can surely be simplified
vec3 barycentric_hex(vec3 uv_rhom, ivec3 t)
{
    vec3 f = fract(uv_rhom);
    // this flips coordinates so they work for 
    // up and down pointing tris
    bool upsidedown = (t.x + t.y + t.z) % 2  != 0;

    f.x = upsidedown ? 1.0 - f.x : f.x;
    f.y = upsidedown ? 1.0 - f.y : f.y;
    f.z = upsidedown ? f.z : 1.0 - f.z;

    // this rotates the orientation so that
    // successive tiles match corner colors
    int orientation_x = (100 + t.x) % 3;
    int orientation_y = (100 + t.y) % 3;

    // This is about as annoying as it can be! Why?
    if (!upsidedown)
    {
        if (orientation_x == 1)
        {
            f = f.zxy;
        }
        else if (orientation_x == 2)
        {
            f = f.yzx;
        }

        if (orientation_y == 1)
        {
            f = f.yzx;
        }
        else if (orientation_y == 2)
        {
            f = f.zxy;
        }
    }
    else
    {
        if (orientation_x == 0)
        {
            f = f.yxz;
        }
        else if (orientation_x == 1)
        {
            f = f.zyx;
        }
        else if (orientation_x == 2)
        {
            f = f.xzy;
        }

        if (orientation_y == 1)
        {
            f = f.yzx;
        }
        else if (orientation_y == 2)
        {
            f = f.zxy;
        }
    }
    
    return f;
}

vec3 barycentric(vec3 uv_rhom, ivec3 t)
{
    bool upsidedown = (t.x + t.y + t.z) % 2  != 0;

    float x = upsidedown ? 1.0 - fract(uv_rhom.x): fract(uv_rhom.x);
    float y = upsidedown ? 1.0 - fract(uv_rhom.y): fract(uv_rhom.y);
    float z = upsidedown ? fract(uv_rhom.z) : 1.0 - fract(uv_rhom.z);
    return vec3(x,y,z);
}

float sphere(vec3 bary, float radius)
{
    return length(bary) - radius;
}

float sdBox( in vec2 p, in vec2 b )
{
    vec2 d = abs(p)-b;
    return length(max(d,0.0)) + min(max(d.x,d.y),0.0);
}

vec3 rhombus_coords(vec2 screen_coord)
{
    vec2 uv = screen_coord/iResolution.xy;
    uv = 2.0 * uv  - 1.0;
    uv.x *= iResolution.x / iResolution.y;

    uv *= 6.0;

    float x_scale = 1.0 / (2.0 * IRT3);
    float x_offset  = 0.5 * uv.y;
    vec3 uv_rhom = vec3(uv.x * x_scale - x_offset, uv.y, uv.x * x_scale + x_offset);

    return uv_rhom;
}

// a distance function in barycentric coordinates that draws an eq triangle
float triSdf(vec3 b, vec3 p, float radius)
{
    // play around with the removing various minus signs and abs to make cool stuff
    vec3 diff = p - b;
    if (diff.x > 0.0 && diff.y > 0.0)
    {
        return abs(diff.z) - radius;
    }
    else if (diff.x > 0.0 && diff.z < 0.0)
    {
        return abs(diff.y) - radius;
    } 
    return abs(diff.x) - radius;
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec3 uv_rhom = rhombus_coords(fragCoord);
    vec3 mouse_rhom = rhombus_coords(iMouse.xy);

    // work out triangle tile int coord
    ivec3 t = tile_coord(uv_rhom);
    ivec3 t_mouse = tile_coord(mouse_rhom);
    // work out barycentric coord

    
    //vec3 b = barycentric(uv_rhom, upsidedown);
    vec3 b = barycentric_hex(uv_rhom, t);
    vec3 b_mouse = barycentric_hex(mouse_rhom, t_mouse);

    // draw something meaningful, e.g. a hue triangle
    vec3 hue = b;

    float d = triSdf(b, b_mouse, 0.1);

    hue = mix(hue, vec3(0.0), 1.0 - smoothstep(0.0, 0.02, d));

    // Output to screen
    fragColor = vec4(hue,1.0);
}