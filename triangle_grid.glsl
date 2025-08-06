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

vec3 barycentric(vec3 uv_rhom, bool upsidedown)
{
    float x = upsidedown ? 1.0 - fract(uv_rhom.x): fract(uv_rhom.x);
    float y = upsidedown ? 1.0 - fract(uv_rhom.y): fract(uv_rhom.y);
    float z = upsidedown ? fract(uv_rhom.z) : 1.0 - fract(uv_rhom.z);
    return normalize(vec3(x,y,z));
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

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 uv = fragCoord/iResolution.xy;
    uv = 2.0 * uv  - 1.0;
    uv.x *= iResolution.x / iResolution.y;

    uv *= 5.0;

    float x_scale = 1.0 / (2.0 * IRT3);
    float x_offset  = 0.5 * uv.y;
    vec3 uv_rhom = vec3(uv.x * x_scale - x_offset, uv.y, uv.x * x_scale + x_offset);

    // work out triangle tile int coord
    ivec3 t = tile_coord(uv_rhom);
    bool upsidedown = (t.x+ t.y + t.z) % 2 != 0;
    // work out barycentric coord
    vec3 b = barycentric(uv_rhom, upsidedown);

    int ox = abs(t.x % 2);
    int oy = abs(t.y % 2);
    int oz = abs(t.z % 2);

    // draw something meaningful, e.g. a hue triangle
    vec3 hue = b;
    vec3 col = mix(colors[(ox + oy + oz) % 3], b, 0.5);

    //vec3 poly[3] = vec3[3](vec3(1.0, 2.0, 2.0), vec3(2.5, 0.2, 0.5), vec3(0.0, 10., 10.));

    b -= 0.3333; // this puts 0,0,0 at the center
    // b *= 1.5; // this puts 1 at the corners 
    float d = sdBox(b.xy, vec2(0.1, 0.1));
    col = mix(vec3(0.0), hue, smoothstep(0.0, 0.01, d));

    // Output to screen
    fragColor = vec4(col,1.0);
}