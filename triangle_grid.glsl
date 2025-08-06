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
    int x = int(floor(uv_rhom.x));
    int y = int(floor(uv_rhom.y));
    int z = int(floor(uv_rhom.z));
    return ivec3(x,y,z);
}

vec3 barycentric(vec3 uv_rhom)
{
    // TODO this is wrong and a complete guess
    float x = fract(uv_rhom.x);
    float y = fract(uv_rhom.y);
    float z = fract(uv_rhom.z);
    return normalize(vec3(x,y,z));
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 uv = fragCoord/iResolution.xy;
    uv = 2.0 * uv  - 1.0;
    uv.x *= iResolution.x / iResolution.y;

    uv *= 10.0;

    // tilt the grid to create equilateral rhombus
    float x_scale = 1.0 / (2.0 * IRT3);
    float x_offset  = 0.5 * uv.y;
    vec3 uv_rhom = vec3(uv.x * x_scale - x_offset, uv.y, uv.x * x_scale + x_offset);

    // work out triangle tile int coord
    ivec3 t = tile_coord(uv_rhom);
    // work out barycentric coord
    vec3 b = barycentric(uv_rhom);

    int ox = abs(t.x % 2);
    int oy = abs(t.y % 2);
    int oz = abs(t.z % 2);

    // draw something meaningful, e.g. a hue triangle
    vec3 col = colors[(ox + oy + oz) % 3];

    // Output to screen
    fragColor = vec4(col,1.0);
}