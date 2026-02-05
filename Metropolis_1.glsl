const float crenX = 0.05;
const float winSetback = 0.03;
const float crenSpacing = 2.0;
const float inv_floor_height = 15.0;
const vec3 lightColor = vec3(1.0, 0.9, 0.8);

float hash(float n) {
    return fract(sin(n + 653.35) * 43758.5453);
}

void repX(inout vec3 uv, in float N, in float spacing)
{
    float x = uv.x / spacing;
    uv.x = spacing * (x > (N - .5) 
                      ? x - N
                      : x < (-N + .5) 
                        ? x + N
                        : fract(x + .5) - .5);
}

float rep(float c, in float N, in float spacing)
{
    float x = c / spacing;
    return spacing * (x > (N - .5) 
                      ? x - N
                      : x < (-N + .5) 
                        ? x + N
                        : fract(x + .5) - .5);
}

float sdBox( in vec3 p, in vec3 b )
{
    vec3 d = abs(p)-b;
    return length(max(d,0.0)) + min(max(max(d.x,d.y), d.z),0.0);
}

struct Block
{
    float d;
    bool win;
};

Block sdBlock(vec3 p, vec3 size)
{
    p.x = rep(p.x, floor(size.x / crenX), crenX * crenSpacing);
    float d_win = sdBox(p - vec3(0.0, 0.0, 0.0), vec3(0.03, size.y - winSetback, size.z - winSetback));
    float d_col = sdBox(p - vec3(crenX, 0.0, 0.0), vec3(0.02, size.y, size.z))- 0.001;
    d_col = min(d_col, sdBox(p - vec3(-crenX, 0.0, 0.0), vec3(0.02, size.y, size.z))- 0.001);
    return Block(min(d_win, d_col), d_win < d_col);
}

Block sceneSDF(vec3 p) {
    float planeDist = p.y + 0.2;
    p.x = rep(p.x, 2.0, 2.5);
    p.z = rep(p.z, 1.0, 6.5);
    p = abs(p);

    Block blocks[5];
    blocks[0] = sdBlock(p, vec3(0.37, 1.3, 0.75));
    blocks[1] = sdBlock(p, vec3(0.17, 3.0, 0.5));
    blocks[2] = sdBlock(p - vec3(0.5, 0.0, 0.0), vec3(0.07, 6.0, 0.35));
    //blocks[3] = sdBlock(p, vec3(0.2, 8.0, 0.2));
    blocks[3] = sdBlock(p- vec3(0.31, 0.0, 0.0), vec3(0.07, 8.0, 0.25));
    blocks[4] = sdBlock(p, vec3(0.15, 10.0, 0.18));
    
    Block closest = blocks[0];
    for (int i = 1; i < 5; i++) {
       if (blocks[i].d < closest.d) {
          closest = blocks[i];
       }
    }
    
    return Block(min(closest.d, planeDist), closest.win);
}

vec3 estimateNormal(vec3 p) {
    float eps = 0.001;
    return normalize(vec3(
        sceneSDF(p + vec3(eps, 0, 0)).d - sceneSDF(p - vec3(eps, 0, 0)).d,
        sceneSDF(p + vec3(0, eps, 0)).d - sceneSDF(p - vec3(0, eps, 0)).d,
        sceneSDF(p + vec3(0, 0, eps)).d - sceneSDF(p - vec3(0, 0, eps)).d
    ));
}

Block raymarch(vec3 ro, vec3 rd, out vec3 p) {
    float t = 0.0;
    for (int i = 0; i < 700; i++) {
        p = ro + rd * t;
        Block o = sceneSDF(p);
        float d = o.d;
        if (d < 0.001) return Block(t, o.win);
        t += d;
        if (t > 200.0) break;
    }
    return Block(-1.0, false);
}

float softshadow( in vec3 ro, in vec3 rd, float mint, float maxt, float k ) {
    float res = 1.0;
    float t = mint;
    for( int i=0; i<256 && t<maxt; i++ )
    {
        float h = sceneSDF(ro + rd*t).d;
        if( h<0.001 )
            return 0.0;
        t += h;
    }
    return res;
}

float spotActivation(float cosAngle)
{
    float spotWidth = 0.05;
    float spotSmooth = 0.03;
    return smoothstep(spotWidth + spotSmooth, spotWidth, abs(cosAngle - 1.0));
}

float calcSpot(vec3 t, vec3 l, vec3 p)
{// direction the spotlight is pointing
    vec3 lightNorm = normalize(t - l);
    // direction from point to light
    vec3 lightDir = normalize(p - l);
    float lightDist = length(p - l);

    // cosAngle between direction to light and spotlight direction
    float cosAngle = dot(lightDir, lightNorm);
    float spotFactor = spotActivation(cosAngle);
    // march from hit point to light
    float shadow = softshadow(p, normalize(l-p), 0.01, lightDist, 10.0); 
    return shadow * spotFactor * (4.0 / (lightDist * lightDist)); // inverse square falloff
}

float tri(in float phase) {
    float dp = 2.0 * phase;
    return min(dp, 2.0 - dp);
}

// Lighting
vec3 lighting(vec3 p, vec3 n, vec3 ro, bool win) {
    bool isWin = fract(p.y * inv_floor_height) < 0.5 && win;
    bool front = p.z > 1.0;
    
    // create spotlights
    vec3 l = vec3(front ? 1.5 : -0.5, 0.1, 1.4);
    vec3 t = vec3(sin(iTime * 0.4), 4.0 + sin(iTime * 0.5), 0.0); // light target
    
    float spot1 = calcSpot(t,l,p);

    vec3 l2 = vec3(-0.7, 0.01, 2.2); // light position
    vec3 t2 = vec3(2.0 * sin(iTime * 0.24), 3.0 + sin(iTime * 0.73), 1.0); // light target

    // repeat spot in z
    p.z = rep(p.z, 1.0, 6.5);
    float spot2 = calcSpot(t2,l2,p);

    // Combine
    float color = (spot1 + spot2);
    color += 0.04; // ambient

    // street light uplight
    vec3 streetLightPos = vec3(0.0, 0.0, 1.0);    

    // repeat street lights along x axis
    p.x = tri(fract(p.x * 1.1)) / 1.5;
    vec3 toLight = normalize(streetLightPos - p);
    float streetLightDist = 0.5 * length(streetLightPos - p);
    float streetLightAmt = 1.0 / (streetLightDist) * max(dot(toLight, n), 0.0);
    color += streetLightAmt * 0.4;

    // window lights
    bool on = front && hash(floor(p.y * inv_floor_height)) > 0.7 + 0.5 * sin(iTime * 0.01) && win;
    on = on && hash(floor(0.25 * p.x / crenX + 0.5) * floor(p.y * inv_floor_height)) > 0.7 + 0.5 * cos(iTime * 0.0736);
    color = isWin ? on ? 1.0 : 0.0 : color;

    return vec3(color);
}

vec2 rotate2D(vec2 uv, float s, float c)
{
    return mat2(c, -s, s, c) * uv;
}

float background(vec2 sampleUV)
{
    float angle1 = sin(iTime * 0.1) * 0.1 + 0.5;
    float spot1 = atan(sampleUV.x, sampleUV.y+0.5) / 3.1416 + 0.5;
    float bright1 = 0.3 * smoothstep(0.04, 0.02, abs(spot1 - angle1));
    
    float angle2 = sin(iTime * 0.23 + 0.5) * 0.1 + 0.5;
    float spot2 = atan(sampleUV.x+0.4, sampleUV.y+0.5) / 3.1416 + 0.5;
    float bright2 = 0.4 * smoothstep(0.03, 0.01, abs(spot2 - angle2));
    
    float angle3 = sin(iTime * 0.178 + 0.12) * 0.1 + 0.5;
    float spot3 = atan(sampleUV.x-0.4, sampleUV.y+0.5) / 3.1416 + 0.5;
    float bright3 = 0.4 * smoothstep(0.06, 0.0, abs(spot3 - angle3));
    
    return (sampleUV.y < -0.4 ? 0.1 : mix(0.1, -0.5, sampleUV.y)) + bright1 + bright2 + bright3;
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 uv = (fragCoord.xy - 0.5 * iResolution.xy) / iResolution.y;
    
    // Antialiasing settings
    int AA_SAMPLES = 2; // Variable number of AA samples (2x2 = 4 samples)
    vec3 col = vec3(0.0);
    
    // Sample multiple pixels for antialiasing
    for(int i = 0; i < AA_SAMPLES; i++) {
        for(int j = 0; j < AA_SAMPLES; j++) {
            vec2 offset = vec2(float(i), float(j)) / float(AA_SAMPLES) - 0.5;
            vec2 sampleUV = uv + offset / iResolution.y;
            
            vec3 ro = vec3(0.0, 0.0, 13.0);
            vec3 rd = normalize(vec3(sampleUV, -1.0));
            
            // rotate rd slightly upwards
            float a = -0.52;
            rd.yz = rotate2D(rd.yz, sin(a), cos(a));

            vec3 p;
            Block b = raymarch(ro, rd, p);

            vec3 sampleCol;
            if (b.d > 0.0) {
                vec3 n = estimateNormal(p);
                sampleCol = lightColor * lighting(p, n, ro, b.win);
            } else {
                sampleCol = lightColor * background(sampleUV);
            }
            
            col += sampleCol;
        }
    }
    
    // Average the samples
    col /= float(AA_SAMPLES * AA_SAMPLES);
    
    fragColor = vec4(col, 1.0);
}