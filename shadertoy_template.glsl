#define TAU 6.2831853072

bool check_rad(vec2 uv, vec2 scale)
{
    float angle = atan(uv.x,uv.y);
    bool rot_check = fract(scale.y * angle / TAU) > 0.5;
    float r = length(uv);
    return fract((1.0 / r) * scale.x) > 0.5 != rot_check;
}

float softsquare(in float phase, in float smoothness)
{
    float pw = 0.5;
    float s1 = smoothstep(0.0, smoothness, phase);
    float s2 = smoothstep(pw, pw + smoothness, phase);
    return 2.0 * (s1 - s2) - 1.0;
}

float spiral(vec2 uv, vec2 scale, float res)
{
    float mix_size = 90.0 / res;
    float angle = atan(uv.x,uv.y);
    float f_ang = fract(scale.y * angle / TAU + iTime);
    float sq_ang = softsquare(f_ang, 0.);

    float r = length(uv);
    float spiral_size = 1.0 / (r * scale.x);
    float f_rad = fract(spiral_size  + angle / TAU + iTime);
    float f_rad_smooth = softsquare(f_rad, spiral_size / 8.0);

    return f_rad_smooth * sq_ang;
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 uv = fragCoord/iResolution.xy;
    uv -= 0.5;
    uv.x *= iResolution.x / iResolution.y;

    vec3 col = mix(vec3(0.0, 0.0, 1.0), vec3(1.0, 0.0, 0.0),spiral(uv, vec2(8.0, 16.0), iResolution.y));

    // Output to screen
    fragColor = vec4(col,1.0);
}