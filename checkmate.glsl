const float param_eye_height = 0.3;
const float param_movement_speed = 0.4;

const float TAU = 6.283185307179586;
const float PI_1_2 = 1.57079632679;

float randomize(float cf) { 

    return (fract(sin(cf+1.320854)*857.748583));
}

float random(vec2 cx, float time) {

    float t = randomize(cx.x+randomize(cx.x)+randomize(cx.y+randomize(cx.y)+randomize(time)));
    return t;
}

mat2 rotate2d(float _angle){
    return mat2(cos(_angle),-sin(_angle),
                sin(_angle),cos(_angle));
}

bool checkers(vec2 uv, float size) {
    float param_tile_side_ratio = 0.75 + 0.18 * sin(iTime / 5.0);
    float param_minisquare_size = 0.25 + 0.25 * sin(iTime / 7.0);
    float param_rotation_angle = TAU * fract(iTime / 30.0);
    float square_size =  sin(iTime / 2.0 + 1.5);
    float ratio = tan(param_tile_side_ratio * PI_1_2);
    
    mat2 rot = rotate2d(param_rotation_angle);
    vec2 p = rot * uv;

    p = p / size;
    
    float movement = fract(iTime * param_movement_speed);
    p *= vec2(ratio, 1.0 / ratio);
    p += movement;

    bool is_minisquare = abs(fract(p.x) - 0.5) < param_minisquare_size && abs(fract(p.y) - 0.5) < param_minisquare_size;
    vec2 square_dist = abs(2.0 * fract(p)) - 1.0;
    bool is_square = square_dist.x < square_size && square_dist.y < square_size;
    return is_minisquare != is_square;
}

vec2 perspective(vec2 uv) {
    // project the screen coordinates onto a fake xy plane
    float z = param_eye_height / uv.y;

    float x = uv.x * z;

    return vec2(x, z);
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 uv = fragCoord/iResolution.xy;
    uv.x -= 0.5;
    uv.y = 1.0 - uv.y;
    uv.x *= iResolution.x / iResolution.y;
    
    // I imagine this AA would be much faster and less noisy looking 
    // with a persistent frame to mix across rather than so many samples!
    float samples = 20.0;
    vec3 average_col = vec3(0.0);
    for(float sa = 0.; sa < samples; sa++)
    {
        float tRand = fract(iTime + sa * sa);
        vec2 offset = vec2(random(uv, tRand+.682), random(uv, tRand));
        offset /= (4.0 * iResolution.y);
        uv += offset;

        vec2 uv2 = perspective(uv);

        vec3 col = checkers(uv2, 0.1) ? vec3(0.0) : vec3(1.0);
        average_col += col;
    }
    average_col /= samples;
    fragColor = vec4(average_col,1.0);
}