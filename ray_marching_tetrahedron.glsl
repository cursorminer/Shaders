#define PI 3.14159265
#define TAU 6.28318530718

#define x_slow_spin 0.34
#define z_slow_spin 0.6

#define fold_on true
#define x_rot 0.157
#define z_rot 0.35
#define y_rot -2.3

#define ball_size 0.1

#define plane_height -2.0

#define MAX_STEPS 500
#define MAX_DIST 140.0
#define SURFACE_DIST 0.0001
#define INVRT3 0.5773502691896258
#define rot(P,A,a) ( mix( A*dot(P,A), P, cos(a) ) + sin(a)*cross(P,A))

// useful quantities for tetrahedrons
// the distance to the corner from origin is 1
const float s = sqrt(27.0/8.0); // side length
const float r2 = 3.0/(2.0 * sqrt(2.0)); // distance from center of fact to center of edge
const float r2e = 3.0/(4.0 * sqrt(2.0)); // dist from origin to center of face

// coorinates for corners of tetrahedron ceneterd at 0,0,0
// c0 points along x axis
const vec3 c0 = vec3(1.0, 0.0, 0.0);
const vec3 c1 = vec3(-0.5, 0.0, r2);
const vec3 c2 = vec3(-0.5, s * 0.5, -r2e);
const vec3 c3 = vec3(-0.5, s * -0.5, -r2e);

// rotate 120 degrees around x axis
const float c60 = 0.5;
const float s60 = sqrt(3.0) / 2.0;
const mat3 M60x = mat3(1.0, 0.0, 0.0,
                     0.0, c60, -s60,
                     0.0, s60,   c60);
const mat3 M60xInv = mat3(1.0, 0.0, 0.0,
                          0.0, c60,   s60,
                          0.0, -s60,   c60);
const mat3 M120x = mat3(1.0, 0.0, 0.0,
                     0.0, -c60, -s60,
                     0.0, s60,  -c60);

const float c30 = sqrt(3.0) / 2.0;
const float s30 = 0.5;
const mat3 M30x = mat3(1.0, 0.0, 0.0,
                     0.0, c30, -s30,
                     0.0, s30,   c30);
const mat3 M30xInv = mat3(1.0, 0.0, 0.0,
                          0.0,  c30,   s30,
                          0.0, -s30,  c30);

float sdSphere(vec3 p, float radius) {
  return length(p) - radius;
}

vec3 projectToBoundedLine(in vec3 a, in vec3 b, in vec3 p)
{
    vec3 ab = b - a;
    float t = dot(p - a, ab) / dot(ab, ab);
    // this could be changed to max or min, depending on which end you want to be
    // the concave point or convex point, but in the end just a clamp is more convenient
    t = clamp(t, 0.0, 1.0);
    return a + t * ab;
}

// SDF for an edge, which is invalid until you do the correct mirror symmetries
// to duplicate it round the polygon. I.e only valid for a wedge within an 
// angle of [0, 2PI/n]
float sdEdge(in vec3 p, in vec3 start, in vec3 end)
{
    vec3 proj = projectToBoundedLine(start, end, p);
    vec3 vecToLine = p - proj;
    float sign = length(p) < length(proj) ? -1.0 : 1.0;
    return sign * length(p - proj);
}

// IQ capsule between two points
float sdCapsule( vec3 p, vec3 a, vec3 b, float r )
{
  vec3 pa = p - a, ba = b - a;
  float h = clamp( dot(pa,ba)/dot(ba,ba), 0.0, 1.0 );
  return length( pa - ba*h ) - r;
}

vec2 rotate2D(vec2 uv, float s, float c)
{
    return mat2(c, -s, s, c) * uv;
}

// mirror around a plane
vec3 mirror_plane(vec3 p, vec3 normal, float d) {
  float dist = dot(p, normal) + d;// distance from the point to the plane
  return p - abs(2.0 * dist * normal);
}

mat3 rotationMatrix(float angle, vec3 axis) {
  float c = cos(angle);
  float s = sin(angle);
  float oc = 1.0 - c;

  return mat3(oc * axis.x * axis.x + c, oc * axis.x * axis.y - s * axis.z, oc * axis.x * axis.z + s * axis.y,
              oc * axis.x * axis.y + s * axis.z, oc * axis.y * axis.y + c, oc * axis.y * axis.z - s * axis.x,
              oc * axis.x * axis.z - s * axis.y, oc * axis.y * axis.z + s * axis.x, oc * axis.z * axis.z + c);
}

float scene(vec3 p) {
    float d = MAX_DIST;


    float d_plane = p.y - plane_height;

    // p *= rotationMatrix(iTime * x_slow_spin, vec3(0.0, 1.0, 0.0));
    // p *= rotationMatrix(iTime * z_slow_spin, vec3(0.0, 0.0, 1.0));

    p *= 0.5;

    p = M30x * p;
    p.z = abs(p.z);
    p = M30xInv * p;
    // create the first triangle
    p = M30xInv * p;
    p.z = abs(p.z);
    p = M30x * p;
    //p = M60xInv * p;

    float d_sphere_0 = sdSphere(p - c0, ball_size);
    float d_sphere_1 = sdSphere(p - c1, ball_size);
    float d_sphere_2 = sdSphere(p - c2, ball_size);
    float d_sphere_3 = sdSphere(p - c3, ball_size);
    float d_sphere = min(min(d_sphere_0, d_sphere_1), min(d_sphere_2, d_sphere_3));
    
    float d_edge = sdCapsule(p, c0, c1, ball_size * 0.5);
    float d_inner = sdCapsule(p, vec3(0.0), c0, ball_size * 0.5);


    return min(min(min(d_plane, d_sphere), d_edge), d_inner) * 2.0;
}

float raymarch(vec3 ro, vec3 rd) {
  float dO = 0.0;

  for (int i = 0; i < MAX_STEPS; i++) {
    vec3 p = ro + rd * dO;
    float dS = scene(p);

    dO += dS;

    if (dO > MAX_DIST || abs(dS) < SURFACE_DIST) {
      break;
    }
  }
  return dO;
}

vec3 getNormal(vec3 p) {
  vec2 e = vec2(.0001, 0);

  vec3 n =
      scene(p) - vec3(scene(p - e.xyy), scene(p - e.yxy), scene(p - e.yyx));

  return normalize(n);
}

float softShadows(vec3 ro, vec3 rd, float mint, float maxt, float k) {
  float resultingShadowColor = 1.0;
  float t = mint;
  for (int i = 0; i < 50 && t < maxt; i++) {
    float h = scene(ro + rd * t);
    if (h < 0.001)
      return 0.0;
    resultingShadowColor = min(resultingShadowColor, k * h / t);
    t += h;
  }
  return resultingShadowColor;
}

// Add these functions before your scene function
float hash3D(vec3 p) {
    return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float volumeNoise(vec3 p) {
    vec3 cell = floor(p);
    vec3 fade = smoothstep(0.0, 1.0, fract(p));
    
    // Sample 8 corners of the cell
    float c000 = hash3D(cell + vec3(0,0,0));
    float c001 = hash3D(cell + vec3(0,0,1));
    float c010 = hash3D(cell + vec3(0,1,0));
    float c011 = hash3D(cell + vec3(0,1,1));
    float c100 = hash3D(cell + vec3(1,0,0));
    float c101 = hash3D(cell + vec3(1,0,1));
    float c110 = hash3D(cell + vec3(1,1,0));
    float c111 = hash3D(cell + vec3(1,1,1));
    
    // Trilinear interpolation
    float x00 = mix(c000, c100, fade.x);
    float x01 = mix(c001, c101, fade.x);
    float x10 = mix(c010, c110, fade.x);
    float x11 = mix(c011, c111, fade.x);
    
    float y0 = mix(x00, x10, fade.y);
    float y1 = mix(x01, x11, fade.y);
    
    return mix(y0, y1, fade.z);
}

float fractalNoise(vec3 p) {
    float value = 0.0;
    float amplitude = 0.5;
    
    for(int i = 0; i < 4; i++) {
        value += amplitude * volumeNoise(p);
        p *= 4.0;
        amplitude *= 0.5;
    }
    return value;
}

vec3 marbleTexture(vec3 worldPos) {
    // Create marble veining pattern
    float vein1 = fractalNoise(worldPos * 6.1);
    float vein2 = fractalNoise(worldPos * 8.21);
    
    // Combine veins with sine waves for marble effect
    float pattern = sin((worldPos.y + vein1 * .0 + vein2) * 8.0) * 0.5 + 0.5;
    pattern = pow(pattern, 0.3);
    
    // Define marble colors
    vec3 baseColor = vec3(0.3, 0.3, 0.3);
    vec3 veinColor = vec3(0.1, 0.6, 1.0);
    
    return mix(veinColor, baseColor, pattern);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 uv = gl_FragCoord.xy / iResolution.xy;
  uv -= 0.5;
  uv.x *= iResolution.x / iResolution.y;

  vec3 ro = vec3(0.0, 0.0, 12.0);
  vec3 rd = normalize(vec3(uv, -1.0));
  float view_rot_x = 0.25 * (1.0 + sin(iTime * 0.1));
  ro = rot(ro, vec3(1.0, 0.0, 0.0), view_rot_x);
  rd = rot(rd, vec3(1.0, 0.0, 0.0), view_rot_x);
  float view_rot_y = 0.7 * sin(iTime * 0.13256);
  ro = rot(ro, vec3(0.0, 1.0, 0.0), view_rot_y);
  rd = rot(rd, vec3(0.0, 1.0, 0.0), view_rot_y);

  float d = raymarch(ro, rd);
  vec3 p = ro + rd * d;

  vec3 color = vec3(0.01);

  if (d < MAX_DIST) {
    vec3 normal = getNormal(p);
    vec3 lightPosition = vec3(0.0, 600.0, 0.0);
    vec3 lightDirection = normalize(lightPosition - p);
    vec3 viewDirection = normalize(ro - p);

    float diffuseDot = dot(normal, lightDirection) * 0.5 + 0.5;
    float diffuseMax = max(0.0, dot(normal, lightDirection));
    float diffuseMix = mix(diffuseDot, diffuseMax, 0.8);

    vec3 halfVector = normalize(lightDirection + viewDirection);
    float blinnSpecular = pow(max(dot(normal, halfVector), 0.0), 128.0);

    float interp = smoothstep(plane_height, plane_height + 0.35, p.y);
    vec3 marble_coord = p; //mix(p, fold_space(p), interp);
    vec3 marbleColor = marbleTexture(marble_coord * 0.2);
    float shadows = softShadows(p, lightDirection, 0.1, 10.0, 20.0);

    // Combine diffuse and specular
    vec3 diffuseComponent = marbleColor * diffuseMix * (0.05 + 0.8 * shadows);
    vec3 specularComponent = vec3(1.0, 0.95, 0.9) * blinnSpecular * shadows;
    
    color = diffuseComponent + specularComponent * 0.8; // Control specular intensity
  }
  color = sqrt(color);
  fragColor = vec4(color, 1.0);
}
