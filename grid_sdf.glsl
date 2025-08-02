const float param = 0.8;
const float param_eye_height = 1.0;

const float PI_1_2 = 1.57079632679;

// circular
float smin( float a, float b, float k )
{
    k *= 1.0/(1.0-sqrt(0.5));
    float h = max( k-abs(a-b), 0.0 )/k;
    return min(a,b) - k*0.5*(1.0+h-sqrt(1.0-h*(h-2.0)));
}

float grid_sdf(vec2 p, vec2 scale)
{
    vec2 g = abs(fract(p * scale) - 0.5) * scale;
    return smin(g.x, g.y, 0.3);
}

vec2 perspective(vec2 uv) {
    // project the screen coordinates onto a fake xy plane
    float z = param_eye_height / uv.y;

    float x = uv.x * z;

    return vec2(x, z);
}

float lerp(float a, float b, float t) {
    return a + t * (b - a);
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 uv = fragCoord/iResolution.xy;
    uv = uv * 2.0 - 1.0;
    uv.x *= iResolution.x / iResolution.y;

    uv = perspective(uv);   

    float depth = 1.0 / abs(uv.y);
    float d = grid_sdf(uv, vec2(4.0)) * depth;

    vec3 bg_color = vec3(0.4);
    vec3 line_color = vec3(0.0, 1.0, 1.0);

    float min_step = 0.09;
    float max_step = 0.4;
    vec3 col = mix(bg_color, line_color, smoothstep(min_step, min_step + lerp(min_step,  max_step,  pow((1.0 - depth), 2.0)), d));
    fragColor = vec4(col,1.0);
}