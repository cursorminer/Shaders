// Shadertoy Template
// Created: 2025-12-12

// Common constants
#define PI 3.14159265359
#define TAU 6.28318530718

#define STREET_GRID_SIZE 0.125

const float STREET_WIDTH = 0.05;
const float BLOCK_PROP = 0.9;
const float LIGHTS_PER_BLOCK = 3.0;

const float CREN_GRID_SIZE = 1.0 / 8.0;

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    // Normalized pixel coordinates (from 0 to 1)
    vec2 uv = fragCoord/iResolution.xy;
    
    // Center coordinates and fix aspect ratio
    uv -= 0.5;
    uv.x *= iResolution.x / iResolution.y;
    
    // Time variable
    float t = iTime;

    uv = 2.0 * (fract(uv * (1.0 / (2.0 * STREET_GRID_SIZE)) + 0.5) - 0.5);


    
    // blocks in black, streets in white
    vec2 uvcren = uv / BLOCK_PROP;
    uvcren = (fract(uv * (1.0 / (2.0 * CREN_GRID_SIZE))) - 0.5) * 2.0;
    vec3 col = vec3(uvcren.x, uvcren.y, 0.0);

    bool isStreet = abs(uv.x) > BLOCK_PROP || abs(uv.y) > BLOCK_PROP;
    if (isStreet) {
        // work out street light grid
        const float lightGridSize = 1.0 / LIGHTS_PER_BLOCK;
        vec2 uvLightGrid = abs(uv) / lightGridSize;
        uvLightGrid = (fract(uvLightGrid) - 0.5) * 2.0;
        
        col = length(uvLightGrid - vec2(0.6, 0.6)) > 0.1 ? vec3(0.5) : vec3(1.0, 1.0, 0.0);   
    }

    // red dot at 0,0
    if (length(uv - vec2(0.0)) < 0.02) {
        col = vec3(1.0, 0.0, 0.0);
    }
    
    // Output to screen
    fragColor = vec4(col, 1.0);
}