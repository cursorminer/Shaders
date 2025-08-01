
const float cuboid_length = 0.09;
const float cuboid_depth = 0.12;
const float cuboid_thickness = 0.03;
const float plane_spacing_factor = 2.0; // distance between planes, set this high to only see one vert and one horiz line

const float smoothness = 0.01;

const float speed = 0.18;

// triangle wave oscillating between min and max in time period
float triangle(in float low , in float high, in float period, in float time)
{
    float double_phase = 2.0 * fract(time / period);
    float norm = min(double_phase, 2.0 - double_phase);
    return low + norm * (high - low);
}

// centered around the origin
float rectangle_sdf(vec2 p, vec2 size)
{
    vec2 d1 = abs(p) - size;
    return min(max(d1.x, d1.y), 0.0) + length(max(d1, 0.0));
}

float cuboid_top_sdf(vec2 p, vec3 size)
{
    vec2 to_top_base = vec2(size.z, size.z + size.y);
    p -= to_top_base;
    // we shear the x coordinate by y
    p.x -= p.y;
    // and finally we return the rectangle SDF
    return rectangle_sdf(p, vec2(size.x, size.z));
}

float cuboid_right_sdf(vec2 p, vec3 size)
{
    vec2 to_right_front = vec2(size.z + size.x, size.z);
    p -= to_right_front;
    p.y -= p.x;
    return rectangle_sdf(p, vec2(size.z, size.y));
}

vec2 repeat_coords(vec2 uv, in vec2 offset, in vec2 repeat)
{ 
    // repeat an area, we're repeating the -1,1 because we have a centered rectangle sdf
    return 2.0 * fract((uv + offset) / repeat) - 1.0;
}

// an infinite dashed line, offset by 'offset'
float dashed_line_sdf(vec2 uv, vec2 offset, vec2 size, vec2 repeat)
{
    uv = repeat_coords(uv, offset, repeat);
    size = size / repeat;
    float d = rectangle_sdf(uv , size);
    return d;
}

float dashed_top_sdf(vec2 uv, vec2 offset, vec2 size, vec2 repeat)
{
    uv = repeat_coords(uv, offset, repeat);
    size = size / repeat;
    float d = cuboid_top_sdf(uv, vec3(size.x, size.y, cuboid_depth));
    return d;
}

float dashed_right_sdf(vec2 uv, vec2 offset, vec2 size, vec2 repeat)
{
    uv = repeat_coords(uv, offset, repeat);
    size = size / repeat;
    float d = cuboid_right_sdf(uv, vec3(size.x, size.y, cuboid_depth));
    return d;
}


 vec3 verticals(in vec2 uv, in float cuboid_length_vert, in float move, in float cuboid_thickness)
 {
    float gap_between_lines = cuboid_length + cuboid_thickness;
    vec2 repeat_distance_vert = vec2(gap_between_lines * plane_spacing_factor, gap_between_lines * 2.0);
    vec2 offset_vert = vec2(0.0, -move);
    vec2 size_vert = vec2(cuboid_thickness,  cuboid_length_vert);   
    
    float d_front = dashed_line_sdf(uv, offset_vert, size_vert, repeat_distance_vert);
    float d_top = dashed_top_sdf(uv, offset_vert, size_vert, repeat_distance_vert);
    float d_right = dashed_right_sdf(uv, offset_vert, size_vert, repeat_distance_vert);

    return vec3(d_front, d_top, d_right);
 }

 vec3 horizontals(in vec2 uv, in float cuboid_length_horiz, in float move, in float cuboid_thickness)
 {

    float gap_between_lines = cuboid_length + cuboid_thickness;
    vec2 repeat_distance_horiz = vec2(gap_between_lines * 2.0, gap_between_lines * plane_spacing_factor);

    float offset_to_find_gap = gap_between_lines * plane_spacing_factor / 2.0;
    vec2 offset_horiz = vec2(move + offset_to_find_gap, 0.0);
    vec2 size_horiz = vec2(cuboid_length_horiz, cuboid_thickness);

    float d_front = dashed_line_sdf(uv, offset_horiz, size_horiz, repeat_distance_horiz);
    float d_top = dashed_top_sdf(uv, offset_horiz, size_horiz, repeat_distance_horiz);
    float d_right = dashed_right_sdf(uv, offset_horiz, size_horiz, repeat_distance_horiz);

    return vec3(d_front, d_top, d_right);
 }

vec3 mix_colors(in vec3 sdf1, in vec3 sdf2)
{
    // Calculate smooth factors for each shape
    float smooth_front = 1.0 - smoothstep(0.0, smoothness, min(sdf1.x,sdf2.x));
    float smooth_top = 1.0 - smoothstep(0.0, smoothness, min(sdf1.y, sdf2.y));
    float smooth_right = 1.0 - smoothstep(0.0, smoothness, min(sdf1.z, sdf2.z));

    // Define colors for each shape
    vec3 color_front = vec3(0.6);  
    vec3 color_top = vec3(0.9);   
    vec3 color_right = vec3(0.2); 

    vec3 col = vec3(1.0);
    // Blend colors based on smooth factors
    col = mix(col, color_front, smooth_front);
    col = mix(col, color_top, smooth_top);
    col = mix(col, color_right, smooth_right);

    return col;
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 uv = fragCoord/iResolution.xy;
    uv -= 0.5;
    uv.x *= iResolution.x / iResolution.y;

    float movement = iTime * speed;
    // adjust length of lines so that they can be different lengths but just miss each other
    float min_ratio = cuboid_thickness / cuboid_length;
    float ratio = triangle(min_ratio, 2.0 - min_ratio, 9.78232, iTime);
    float cuboid_length_vert = cuboid_length * ratio; // the height of vertically moving cubs
    float cuboid_thickness_horiz  = 2.0 * cuboid_length - cuboid_length_vert; // the width of horizontal moving cubs

    vec3 h = horizontals(uv, cuboid_thickness_horiz, movement, cuboid_thickness);
    vec3 v = verticals(uv, cuboid_length_vert, movement, cuboid_thickness);

    vec3 col = mix_colors(v, h);

    // Output to screen
    fragColor = vec4(col,1.0);
}