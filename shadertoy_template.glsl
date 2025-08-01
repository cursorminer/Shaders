const float param = 0.8;

const float PI_1_2 = 1.57079632679;

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 uv = fragCoord/iResolution.xy;
    uv -= 0.5;
    uv.x *= iResolution.x / iResolution.y;

    vec3 col = vec3(0.5);

    // Output to screen
    fragColor = vec4(col,1.0);
}