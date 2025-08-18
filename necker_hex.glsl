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

vec2 norm_coords(vec2 pixel_coords)
{
    vec2 uv = pixel_coords/iResolution.xy;
    uv = 2.0 * uv  - 1.0;
    uv.x *= iResolution.x / iResolution.y;
    return uv;
}

vec3 rhombus_coords(vec2 uv)
{
    uv *= SCALE_FACTOR;
    
    // we are keeping y the same as we define the height as 1
    // therefore x is scaled by the ratio of base to height
    float x_scale = RT3 / 2.0;

    // the x is offset by the slope of the left ramp of the tri
    // for each y it increases by half the base
    float x_offset  = 0.5 * uv.y;
    vec3 uv_rhom = vec3(uv.x * x_scale - x_offset, uv.y, uv.x * x_scale + x_offset);

    return uv_rhom;
}

int modulo(int x, int N){
    return (x % N + N) % N;
}

vec3 get_fake_cube_cols(ivec3 t)
{
    // to create "big" hexagonal tiles
    // then we have to do this:
    bool bright = modulo((t.x - t.y), 3) == 0;
    bool mid = modulo((t.x + t.z), 3) == 2;

    if (bright)
    {
        return vec3(1.0);
    }
    else if (mid)
    {
        return
         vec3(0.5);
    }
    return vec3(0.0);
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 uv = norm_coords(fragCoord);
    
    vec3 uv_rhom = rhombus_coords(uv);
    
    // get triangle tile int coord
    ivec3 t = tile_coord(uv_rhom);

    vec3 fake_cube = get_fake_cube_cols(t);

    if (t == ivec3(0,0,0))
    {
        fragColor = vec4(1.0, 0.0, 0.0, 1.0);
    }
    else
    {
        fragColor = vec4(fake_cube,1.0);
    }
}