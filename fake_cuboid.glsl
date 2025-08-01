const float cuboid_height = 0.03;
const float cuboid_width = 0.01;
const float cuboid_depth = 0.05;
const float smoothness = 0.0013;

const float PI_1_2 = 1.57079632679;

// centered around the origin
float rectangle_sdf(vec2 p, vec2 size)
{
    vec2 d1 = abs(p) - size;
    return min(max(d1.x, d1.y), 0.0) + length(max(d1, 0.0));
}

float cuboid_top_sdf(vec2 p, float depth)
{
    vec2 to_top_base = vec2(depth, depth + cuboid_height);
    p -= to_top_base;
    // we shear the x coordinate by y
    p.x -= p.y;
    // and finally we return the rectangle SDF
    return rectangle_sdf(p, vec2(cuboid_width, depth));
}

float cuboid_right_sdf(vec2 p, float depth)
{
    vec2 to_right_front = vec2(depth + cuboid_width, depth);
    p -= to_right_front;
    p.y -= p.x;
    return rectangle_sdf(p, vec2(depth, cuboid_height));
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 uv = fragCoord/iResolution.xy;
    uv -= 0.5;
    uv.x *= iResolution.x / iResolution.y;

    float d_front = rectangle_sdf(uv, vec2(cuboid_width, cuboid_height));
    float d_top = cuboid_top_sdf(uv, cuboid_depth);
    float d_right = cuboid_right_sdf(uv, cuboid_depth);

    // Calculate smooth factors for each shape
    float smooth_front = 1.0 - smoothstep(0.0, smoothness, d_front);
    float smooth_top = 1.0 - smoothstep(0.0, smoothness, d_top);
    float smooth_right = 1.0 - smoothstep(0.0, smoothness, d_right);

    // Define colors for each shape
    vec3 color_front = vec3(0.7);  
    vec3 color_top = vec3(1.0);   
    vec3 color_right = vec3(0.2); 
    vec3 background = vec3(0.1, 0.1, 0.1); 

    // Blend colors based on smooth factors
    vec3 col = background;
    col = mix(col, color_front, smooth_front);
    col = mix(col, color_top, smooth_top);
    col = mix(col, color_right, smooth_right);

    // Output to screen
    fragColor = vec4(col, 1.0);
}