const float param_corner_radius = 0.3;
const float param_eye_height = 2.0;
const float param_line_thickness = 0.03;

const float PI_1_2 = 1.57079632679;

float smin( float a, float b, float k )
{
    k *= 1.0/(1.0-sqrt(0.5));
    float h = max( k-abs(a-b), 0.0 )/k;
    return min(a,b) - k*0.5*(1.0+h-sqrt(1.0-h*(h-2.0)));
}

float grid_sdf(vec2 p, vec2 scale, vec2 movement)
{
    vec2 g = abs(fract(p * scale + movement) - 0.5) * scale;
    return smin(g.x, g.y, param_corner_radius);
}

vec2 perspective(vec2 uv, float bend_power) {
    // mirror the y coordinate for top and bottom planes
    uv.y = abs(-uv.y);
    // project the screen coordinates onto a fake xy plane
    float z = pow(param_eye_height / uv.y, bend_power);
    float x = uv.x * z;
    return vec2(x, z);
}

mat2 rotate2d(float _angle){
    return mat2(cos(_angle),-sin(_angle),
                sin(_angle),cos(_angle));
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 uv = fragCoord/iResolution.xy;
    uv = uv * 2.0 - 1.0;
    uv.x *= iResolution.x / iResolution.y;

    float res = iResolution.y / param_eye_height;

    float bend_power = 0.8 + 0.6 * sin(iTime / 5.0);
    vec2 movement = vec2(fract(iTime * 0.8));
    movement.x += 3.267 * sin(iTime / 10.0);
    movement.y += 10.69 * cos(iTime / 5.0);
    float movement_angle = fract(iTime / 30.0) * 6.28318530718;
    mat2 rotation = rotate2d(movement_angle);
    uv = rotation * uv;

    uv = perspective(uv, bend_power);

    uv = rotation * uv; 

    float depth = 1.0 / (length(uv));
    float d = grid_sdf(uv, vec2(4.0), movement) * depth;

    vec3 bg_color = vec3(0.25);
    vec3 line_color = vec3(0.0, 1.0,1.0);

    float min_step = 0.2 / res;
    float max_step = 100.0 / res;

    // blur the lines more for deeper parts of the grid, a kind of fake antialiasing
    float depth_pow = pow((1.0 - depth), 2.0);
    vec3 col = mix(bg_color, line_color * 2.0, 1.0 - smoothstep(min_step, min_step + mix(min_step,  max_step,  depth_pow), d - param_line_thickness));
    col = mix(col, bg_color, depth_pow);

    //  apply coppery metallic glow effect
    col += 0.2 * vec3(smoothstep(0.0, 0.1, d - param_line_thickness)) * vec3(0.3, 0.3, 0.2) / depth_pow;
    
    fragColor = vec4(col,1.0);
}