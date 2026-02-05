const float SCALE_FACTOR = 7.0;
const float param_corner_radius = 0.1;

const float IRT3 = 0.5773502691896258;
const float RT3 = 1.7320508075688772;

ivec3 tile_coord(vec3 uv_rhom)
{
    return ivec3(int(floor(uv_rhom.x)),int(floor(uv_rhom.y)),int(floor(uv_rhom.z)));
}

// Barycentric coordinate, but with hexagonal symmetry
// i.e. a given coordinate always points toward the center of a larger
// hexagonal tile
// TODO this can surely be simplified by using a number of 
// reflections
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

// Normal barycentric coordinates, y points up for up-pointing triangles
// and down for down-pointing triangles
vec3 barycentric(vec3 uv_rhom, ivec3 t)
{
    bool upsidedown = (t.x + t.y + t.z) % 2  != 0;

    float x = upsidedown ? 1.0 - fract(uv_rhom.x): fract(uv_rhom.x);
    float y = upsidedown ? 1.0 - fract(uv_rhom.y): fract(uv_rhom.y);
    float z = upsidedown ? fract(uv_rhom.z) : 1.0 - fract(uv_rhom.z);
    return vec3(x,y,z);
}

vec3 rhombus_coords(vec2 screen_coord)
{
    vec2 uv = screen_coord/iResolution.xy;
    uv = 2.0 * uv  - 1.0;
    uv.x *= iResolution.x / iResolution.y;

    uv *= SCALE_FACTOR;

    // we are keeping y the same as we define the height as 1
    // therefore x is scaled by the ratio of base to height
    // b = 
    float x_scale = RT3 / 2.0;
    // the x is offset by the slope of the left ramp of the tri
    // for each y it increases by half the base
    float x_offset  = 0.5 * uv.y;
    vec3 uv_rhom = vec3(uv.x * x_scale - x_offset, uv.y, uv.x * x_scale + x_offset);

    return uv_rhom;
}

// play around with the removing various minus signs and abs to make cool stuff
float triSdfCool(vec3 b, vec3 p, float radius)
{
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

// also cool
float triSdfCool2(vec3 b, vec3 p, float radius)
{
    vec3 delta = p - b;
    if (delta.x > delta.y && delta.y > delta.z)
    {
        return abs(delta.z) - radius;
    }
    else if (delta.x > delta.y && delta.z < delta.y)
    {
        return delta.y - radius;
    }
    else if (delta.z > delta.x && delta.y < delta.z)
    {
        return delta.y - radius;
    }
    // shouldn't happen
    return 10000.0;
}


// Reminiscent of Islamic patterns
float triSdfCool3(vec3 b, vec3 p, float radius)
{
    float rh = radius; // 1/3 height, or distance from center to mid edge
    float rb = rh * 3.0; // half base, but in bary weirdness not euclid
    vec3 delta = b - p;
    float dx = -delta.z - rh;
    float dy = -delta.y - rh;
    float dz = -delta.x - rh;
    return min(abs(dx), min(abs(dy), abs(dz))); // todo distance to corners
}

// 6-sided asterisk ceneterd at p
float asteriskSdf(vec3 b, vec3 p, float radius)
{
    vec3 delta = b - p;
    return min(abs(delta.x), min(abs(delta.y), abs(delta.z))) - radius;
}

float hexagonSdf(vec3 b, vec3 p, float radius)
{
    vec3 delta = b - p;
    return max(abs(delta.x), max(abs(delta.y), abs(delta.z))) -  radius;
}

// The usual formula for a sphere ends up slightly squashed at the corners
float sphere(vec3 b, vec3 p, float radius)
{
    return length(b - p) - radius;
}

// I would have thought drawing a triangle would be the simplest thing
// but hey ho
float triSdf(vec3 b, vec3 p, float radius)
{
    float rh = radius; // 1/3 height, or distance from center to mid edge
    float rb = rh * 3.0; // half base, but in bary weirdness not euclid
    vec3 del = b - p;
    float dx = del.x - rh;
    float dy = del.y - rh;
    float dz = del.z - rh;
    float d_side = 1000.0;
    if (abs(del.y - del.x) < rb && del.z > rh)
    {
        d_side = dz;
    } else if (abs(del.y - del.z) < rb && del.x > rh)
    {
        d_side = dx;
    } else if (abs(del.x - del.z) < rb && del.y > rh)
    {
        d_side = dy;
    } else if (del.x < rh && del.y < rh && del.z < rh) {
        // inside the triangle, just pick closest side
        d_side = min(del.x, min(del.y, del.z));
    } else {
        //distance to corner
        vec3 px = del + vec3(rh * 2.0, -rh, -rh);
        vec3 py = del + vec3(-rh, rh * 2.0, -rh);
        vec3 pz = del + vec3(-rh, -rh, rh * 2.0);
        d_side = 0.8 * min(length(px), min(length(py), length(pz)));
    }
    return d_side;
}

float sdBox( in vec2 p, in vec2 b )
{
    vec2 d = abs(p)-b;
    return length(max(d,0.0)) + min(max(d.x,d.y),0.0);
}

vec3 get_fake_cube_cols(ivec3 t)
{
    bool x_even = t.x %     2 == 0;
    bool y_even = t.y %     2 == 0;
    bool z_even = t.z %     2 == 0;

    if (z_even && y_even)
    {
        return vec3(0.6, 0.8, 1.0); // light side
    }
    else if (!y_even && x_even)
    {
        return vec3(0.3, 0.5, 0.8); // med side
    }
    else if (!x_even && !z_even)
    {
        return vec3(0.0, 0.0,0.3); // dark side
    }
    else
    {
        return vec3(0.9, 0.4, 0.0); // in between orange
    }
}

vec3 scene(vec2 fragCoord)
{
    vec2 animated_point = vec2(32.0 + 200.0 * sin(iTime / 13.0), 12.0  + 150.0 * sin(iTime / 15.123));
    vec2 animated_point2 = vec2(53.0 + 120.0 * sin(iTime / 9.0), 37.0  + 180.0 * sin(iTime / 16.123));
    vec2 animated_point3 = vec2(12.0 + 100.0 * sin(iTime / 11.0), 53.0  + 120.0 * sin(iTime / 17.123));

    vec3 uv_rhom = rhombus_coords(fragCoord);
    vec3 mouse_rhom = rhombus_coords(iMouse.xy);
    vec3 anim_rhom = rhombus_coords(animated_point);
    vec3 anim_rhom2 = rhombus_coords(animated_point2);
    vec3 anim_rhom3 = rhombus_coords(animated_point3);

    // get triangle tile int coord
    ivec3 t = tile_coord(uv_rhom);
    ivec3 t_mouse = tile_coord(mouse_rhom);
    ivec3 t_anim = tile_coord(anim_rhom);
    ivec3 t_anim2 = tile_coord(anim_rhom2);
    ivec3 t_anim3 = tile_coord(anim_rhom3);

    // get barycentric coords    
    vec3 b = barycentric_hex(uv_rhom, t);
    vec3 b_mouse = barycentric_hex(mouse_rhom, t_mouse);
    vec3 b_anim = barycentric_hex(anim_rhom, t_mouse);
    vec3 b_anim2 = barycentric_hex(anim_rhom2, t_anim2);
    vec3 b_anim3 = barycentric_hex(anim_rhom3, t_anim3);

    vec3 fake_cube = get_fake_cube_cols(t);

    float d1 = triSdfCool3(b, b_anim, 0.3333 * 0.5);
    float d2 = triSdfCool(b, b_anim2, 0.3333 * 0.4);
    float d3 = triSdfCool(b, b_anim3, 0.01);

    vec3 col = mix(fake_cube, vec3(0.3, 0.7, 0.9), 1.0 - smoothstep(0.0, 0.08, d2));
    col = mix(vec3(0.0, 0.6, 0.9), col, smoothstep(0.0, 0.02, d1));
    return mix(vec3(0.9, 1.0, 1.0), col, smoothstep(0.0, 0.08, d3));
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec3 col = scene(fragCoord);

    fragColor = vec4(col,1.0);
}