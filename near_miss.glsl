const float line_length = 0.03;
const float line_width = 0.006;

const float PI_1_2 = 1.57079632679;

float rectangle_sdf(vec2 p, vec2 size)
{
    vec2 d1 = abs(p) - size;
    return min(max(d1.x, d1.y), 0.0) + length(max(d1, 0.0));
}

// an infinite dashed line, offset by 'offset'
float dashed_line_sdf(vec2 uv, vec2 offset, vec2 size, vec2 repeat)
{

    vec2 uv_repeat = fract((uv + offset) / repeat);
    size = size / repeat;
    float d = rectangle_sdf(uv_repeat, size);
    return d;
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 uv = fragCoord/iResolution.xy;
    uv -= 0.5;
    uv.x *= iResolution.x / iResolution.y;

    float move = iTime / 10.0;

    float gap = line_length + line_width;
    float plane_spacing = 12.0;
    vec2 repeat_distance_vert = vec2(gap * plane_spacing, gap * 2.0);
    vec2 repeat_distance_horiz = vec2(gap * 2.0, gap * plane_spacing);

    float d_vert = dashed_line_sdf(uv, vec2(gap,move), vec2(line_width, line_length), repeat_distance_vert);
    float d_horiz = dashed_line_sdf(uv, vec2(move, 0.0), vec2(line_length, line_width), repeat_distance_horiz);

    vec3 col = vec3(smoothstep(0.0, 0.001, min(d_vert, d_horiz)));

    // Output to screen
    fragColor = vec4(col,1.0);
}