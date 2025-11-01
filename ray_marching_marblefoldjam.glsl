#define PI 3.14159265
#define TAU 6.28318530718

#define x_slow_spin 0.14
#define z_slow_spin 0.2

#define fold_on true
#define x_rot 0.157
#define z_rot 0.35
#define y_rot -2.3

#define plane_height -2.0

#define MAX_STEPS 500
#define MAX_DIST 140.0
#define SURFACE_DIST 0.0001
#define INVRT3 0.5773502691896258
#define rot(P,A,a) ( mix( A*dot(P,A), P, cos(a) ) + sin(a)*cross(P,A))

// IQ sdf
float sdBoxFrame( vec3 p, vec3 b, float e )
{
       p = abs(p  )-b;
  vec3 q = abs(p+e)-e;
  return min(min(
      length(max(vec3(p.x,q.y,q.z),0.0))+min(max(p.x,max(q.y,q.z)),0.0),
      length(max(vec3(q.x,p.y,q.z),0.0))+min(max(q.x,max(p.y,q.z)),0.0)),
      length(max(vec3(q.x,q.y,p.z),0.0))+min(max(q.x,max(q.y,p.z)),0.0));
}

float sdSphere(vec3 p, float radius) {
  return length(p) - radius;
}

float sdBox( vec3 p, vec3 b )
{
  vec3 q = abs(p) - b;
  return length(max(q,0.0)) + min(max(q.x,max(q.y,q.z)),0.0);
}

float sdRoundBox( vec3 p, vec3 b, float r )
{
  vec3 q = abs(p) - b + r;
  return length(max(q,0.0)) + min(max(q.x,max(q.y,q.z)),0.0) - r;
}

float sdCylinder( vec3 p, float r, float h )
{
  vec2 d = abs(vec2(length(p.xz),p.y)) - vec2(r,h);

  return min(max(d.x,d.y),0.0);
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

vec2 rotate2D(vec2 uv, float s, float c)
{
    return mat2(c, -s, s, c) * uv;
}

// Note does not have optimizations for factorisable symmetries
// where you don't need to do all the rotations
vec2 symmetrize(vec2 uv, float angle)
{
    float s = sin(angle);
    float c = cos(angle);

    for(float a = angle; a < TAU; a += angle)
    {
        uv = rotate2D(uv, s, c);
        uv.y = abs(uv.y);
    }
    uv = rotate2D(uv, sin(angle / 2.0), cos(angle / 2.0));
    uv.y = abs(uv.y);
    return uv;
}
float smoothmin(float a, float b, float k) {
  float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
  return mix(b, a, h) - k * h * (1.0 - h);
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

vec3 fold_space(vec3 p)
{
    if (!fold_on)
      return p;
    p *= rotationMatrix(iTime * x_slow_spin, vec3(0.0, 1.0, 0.0));
    p *= rotationMatrix(iTime * z_slow_spin, vec3(0.0, 0.0, 1.0));

    p *= rotationMatrix(TAU * y_rot, vec3(1.0, 0.0, 0.0));
    p.xy = symmetrize(p.xy, TAU / 2.0);
    p.yz = symmetrize(p.yz, TAU / 6.0);
    p.xy = symmetrize(p.xy, TAU / 4.0);
    p.xz = symmetrize(p.xz, TAU / 3.0);

    // rotate the scene
    p *= rotationMatrix(TAU * x_rot, vec3(0.0, 1.0, 0.0));
    p *= rotationMatrix(TAU * z_rot, vec3(0.0, 0.0, 1.0));
    p *= rotationMatrix(TAU * y_rot, vec3(1.0, 0.0, 0.0));

    p.yz = symmetrize(p.yz, TAU / 2.0);
    p.xz = symmetrize(p.xz, TAU / 5.0);
    p.xy = symmetrize(p.xy, TAU / 4.0);
    p.yz = symmetrize(p.yz, TAU / 5.0);
    return p;
}

float scene(vec3 p) {
    float d = MAX_DIST;

    float d_plane = p.y - plane_height;

    p = fold_space(p);

    vec3 box_pos_0 = vec3(0.8, 2.0, 0.0);
    vec3 box_pos_1 = vec3(0.0, 0.4, 0.2);
    vec3 box_pos_2 = vec3(0.8, 0.6, -0.3);
    vec3 box_pos_3 = vec3(0.3, 0.4, 0.0);

    vec3 box_size_1 = vec3(0.3, 3.0, 1.3);
    vec3 box_size_2 = vec3(0.7, 0.5, 0.43);

    vec3 frame_size = vec3(1.7);

    d = sdBox(p - box_pos_0, box_size_1);
    d = smoothmin(d, sdBox(p - box_pos_1, box_size_2), 0.5) - 0.01;
    d = smoothmin(d, sdBox(p -box_pos_2, vec3(0.1, 0.1, 6.2)), 0.5) - 0.01;
    d = smoothmin(d, sdBox(p - box_pos_3, vec3(5.1, 0.05, 0.5)), 0.5) - 0.01;
    p.xy = rotate2D(p.xy, sin(iTime * 0.125), cos(iTime * 0.125));
    d = min(d, sdBoxFrame(p, frame_size, 0.02));
    d = smoothmin(d, d_plane, 0.5);
    return d;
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
    vec3 lightPosition = vec3(2.0, 6.0, 7.0);
    vec3 lightDirection = normalize(lightPosition - p);
    vec3 viewDirection = normalize(ro - p);

    float diffuseDot = dot(normal, lightDirection) * 0.5 + 0.5;
    float diffuseMax = max(0.0, dot(normal, lightDirection));
    float diffuseMix = mix(diffuseDot, diffuseMax, 0.8);

    vec3 halfVector = normalize(lightDirection + viewDirection);
    float blinnSpecular = pow(max(dot(normal, halfVector), 0.0), 128.0);

    float interp = smoothstep(plane_height, plane_height + 0.35, p.y);
    vec3 marble_coord = mix(p, fold_space(p), interp);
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
