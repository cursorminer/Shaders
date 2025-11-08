#define PI 3.14159265
#define TAU 6.28318530718

#define x_slow_spin 0.1
#define z_slow_spin 0.1182

const vec2 cone_angle = vec2(cos(PI * 0.125), sin(PI * 0.125));
#define cone_height 0.5
#define connector_thickness 0.04

#define plane_height -14.0
#define ripple_height 0.09

#define NUM_ITERS 1
#define MAX_STEPS 200
#define MAX_DIST 140.0
#define SURFACE_DIST 0.001
#define INVRT3 0.5773502691896258
#define rot(P,A,a) ( mix( A*dot(P,A), P, cos(a) ) + sin(a)*cross(P,A))

// The corners of a cube
const vec3 cube1 = vec3(1.0, 1.0, 1.0); //a
const vec3 cube2 = vec3(-1.0, 1.0, 1.0); //b
const vec3 cube3 = vec3(-1.0, -1.0, 1.0); //c
const vec3 cube4 = vec3(1.0, -1.0, 1.0); //d
const vec3 cube5 = vec3(1.0, 1.0, -1.0); //e
const vec3 cube6 = vec3(-1.0, 1.0, -1.0); //f
const vec3 cube7 = vec3(-1.0, -1.0, -1.0); //g
const vec3 cube8 = vec3(1.0, -1.0, -1.0);

// The corners of a tetrahedron made from 4 of those cube corners,a,c,f,h
const vec3 tet1 = cube1; //a
const vec3 tet2 = cube3; //c
const vec3 tet3 = cube6; //f
const vec3 tet4 = cube8; //h

const float scale = 12.0;
const float scale_iter = 1.2;

float almostIdentity( float x, float n )
{
    return sqrt(x*x+n*n);
}

float smooth_abs(float x, float n)
{
   return almostIdentity(abs(x), n);
}

void reflectPlane(inout vec3 p, vec3 n) {
    float d = dot(p, n);
    vec3 ref_p = p - 2.0 * d * n;
    float smoothness = 0.05;
    // the coordinates "speed up" towards
    p =  mix(p, ref_p, smoothstep(-smoothness, smoothness, d)); 
}

float sdSphere(vec3 p, float radius) {
  return length(p) - radius;
}

// IQ's capsule between two points
float sdCapsule( vec3 p, vec3 a, vec3 b, float r )
{
  vec3 pa = p - a, ba = b - a;
  float h = clamp( dot(pa,ba)/dot(ba,ba), 0.0, 1.0 );
  return length( pa - ba*h ) - r;
}

mat3 rotationMatrix(float angle, vec3 axis) {
  float c = cos(angle);
  float s = sin(angle);
  float oc = 1.0 - c;

  return mat3(oc * axis.x * axis.x + c, oc * axis.x * axis.y - s * axis.z, oc * axis.x * axis.z + s * axis.y,
              oc * axis.x * axis.y + s * axis.z, oc * axis.y * axis.y + c, oc * axis.y * axis.z - s * axis.x,
              oc * axis.x * axis.z - s * axis.y, oc * axis.y * axis.z + s * axis.x, oc * axis.z * axis.z + c);
}

const mat3 rot_x_90 = mat3(0.0, 0.0, 1.0,
                           0.0, 1.0, 0.0,
                           -1.0, 0.0, 0.0);
const mat3 rot_z_90 = mat3(0.0, -1.0, 0.0,
                           1.0, 0.0, 0.0,
                           0.0, 0.0, 1.0);
const mat3 rot_y_90 = mat3(0.0, 0.0, -1.0,
                           0.0, 1.0, 0.0,
                           1.0, 0.0, 0.0);


float sdCone( vec3 p, vec2 c, float h )
{
  float q = length(p.xz);
  return max(dot(c.xy,vec2(q,p.y)),-h-p.y);
}

void tetrahedral_fold(inout vec3 p)
{
    reflectPlane(p, n12);
    reflectPlane(p, n13);
    reflectPlane(p, n34);
    reflectPlane(p, n23);
    reflectPlane(p, n12);
    reflectPlane(p, n34);
}

void octahedral_fold(inout vec3 p)
{
    reflectPlane(p, ndiag2);
    reflectPlane(p, nx);
    reflectPlane(p, ndiag1);
    reflectPlane(p, ndiag1);
    reflectPlane(p, ny);
    reflectPlane(p, nz);
    reflectPlane(p, ndiag3);
}

void folding(inout vec3 p)
{
    p /= scale;
    p *= rotationMatrix(PI * 0.25, vec3(0.0, 0.0, 1.0));

    mat3 rx = rotationMatrix(iTime * x_slow_spin, vec3(1.0, 0.0, 0.0));
    mat3 rz = rotationMatrix(iTime * z_slow_spin, vec3(0.0, 0.0, 1.0));
    vec3 translate = p1; // + (1.0 + sin(iTime)) * p2 + ( 1.0 + sin(iTime)) * p3;

    for ( int i = 0; i < NUM_ITERS; i++)
    {
        p *= rx;
        octahedral_fold(p);
        p *= scale_iter;
        p-= translate;
        p *= rx;
        p *= rz;
    }
}

vec3 cone_tint(vec3 p)
{
    folding(p);

    float d_sphere_1 = sdCone(p - o1, cone_angle, cone_height);
    float d_sphere_2 = sdCone(p - o2, cone_angle, cone_height);
    float d_sphere_3 = sdCone(p - o3, cone_angle, cone_height);
    float d_sphere_4 = sdCone(p - o4, cone_angle, cone_height);
    float d_sphere_5 = sdCone(p - o5, cone_angle, cone_height);
    float d_sphere_6 = sdCone(p - o6, cone_angle, cone_height);

    float tol = 0.05;

    if(d_sphere_1 < tol)
    {
        return vec3(255, 0, 0) / 255.0;
    }
    if(d_sphere_2 < tol)
    {
        return vec3(220, 205, 232) / 255.0;
    }
    if(d_sphere_3 < tol)
    {
        return vec3(249, 233, 0) / 255.0;
    }
    if(d_sphere_4 < tol)
    {
        return vec3(237, 51, 185)/ 255.0;
    }
    if(d_sphere_5 < tol)
    {
        return vec3(37, 151, 125)/ 255.0;
    }
    if(d_sphere_6 < tol)
    {
        return vec3(237, 151, 15)/ 255.0;
    }
    return vec3(0.0);
}

float softmin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

float scene(vec3 p) {
    float d = MAX_DIST;

    // big ripples
    float big_ripples = ripple_height / (length(p.xz) + 0.2) * sin(length(p.xz) * 2.0 - iTime * 16.1);
    // little ripples
    float little_ripples = ripple_height * 0.3 / (pow(length(p.xz),2.0) + 0.1) * sin(length(p.xz) * 10.0 - iTime * 36.1);
    float d_plane = p.y - plane_height + big_ripples + little_ripples;

    folding(p);
    
    
    float d_edge = sdCapsule(p, o1, o2, connector_thickness);
    d_edge = min(sdCapsule(p, o1, o5, connector_thickness), d_edge);
    d_edge = min(sdCapsule(p, o1, o4, connector_thickness), d_edge);
    d_edge = min(sdCapsule(p, o1, o6, connector_thickness), d_edge);

    d_edge = min(sdCapsule(p, o3, o2, connector_thickness), d_edge);
    d_edge = min(sdCapsule(p, o3, o5, connector_thickness), d_edge);
    d_edge = min(sdCapsule(p, o3, o4, connector_thickness), d_edge);
    d_edge = min(sdCapsule(p, o3, o6, connector_thickness), d_edge);
    
    d_edge = min(sdCapsule(p, o2, o5, connector_thickness), d_edge);
    d_edge = min(sdCapsule(p, o5, o4, connector_thickness), d_edge);
    d_edge = min(sdCapsule(p, o4, o6, connector_thickness), d_edge);
    d_edge = min(sdCapsule(p, o6, o2, connector_thickness), d_edge);
    
    // cones point out at corners
    float d_cone_1 = sdCone(p - o1, cone_angle, cone_height);
    float d_cone_2 = sdCone(p - o2, cone_angle, cone_height);
    float d_cone_3 = sdCone(p - o3, cone_angle, cone_height);
    float d_cone_4 = sdCone(p - o4, cone_angle, cone_height);
    float d_cone_5 = sdCone(p - o5, cone_angle, cone_height);
    float d_cone_6 = sdCone(p - o6, cone_angle, cone_height);

    float d_cone = min(d_cone_1, d_cone_2);
    d_cone = min(d_cone_3, d_cone);
    d_cone = min(d_cone_4, d_cone);
    d_cone = min(d_cone_5, d_cone);
    d_cone = min(d_cone_6, d_cone);
    
    float soft = 0.02;
    
    float d_shape = 0.9 * softmin(d_cone, d_edge, soft) * scale / pow(scale_iter, float(NUM_ITERS));
    return min(d_plane, d_shape );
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

vec3 getNormal(vec3 p, float d) {
  vec2 e = vec2(d, 0);

  vec3 n =
      scene(p) - vec3(scene(p - e.xyy), scene(p - e.yxy), scene(p - e.yyx));

  return normalize(n);
}

float softShadows(vec3 ro, vec3 rd, float mint, float maxt, float k) {
  float resultingShadowColor = 1.0;
  float t = mint;
  for (int i = 0; i < 50 && t < maxt; i++) {
    float h = scene(ro + rd * t) + 0.03;
    if (h < 0.001)
      return 0.0;
    resultingShadowColor = min(resultingShadowColor, k * h / t);
    t += h;
  }
  return resultingShadowColor;
}

float hash3D(vec3 p) {
    return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float volumeNoise(vec3 p) {
    vec3 cell = floor(p);
    vec3 fade = smoothstep(0.0, 1.0, fract(p));
    
    float c000 = hash3D(cell + vec3(0,0,0));
    float c001 = hash3D(cell + vec3(0,0,1));
    float c010 = hash3D(cell + vec3(0,1,0));
    float c011 = hash3D(cell + vec3(0,1,1));
    float c100 = hash3D(cell + vec3(1,0,0));
    float c101 = hash3D(cell + vec3(1,0,1));
    float c110 = hash3D(cell + vec3(1,1,0));
    float c111 = hash3D(cell + vec3(1,1,1));
    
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
    float veip1 = fractalNoise(worldPos * 6.1);
    float veip2 = fractalNoise(worldPos * 8.21);
    float pattern = sin((worldPos.y + veip1 * .0 + veip2) * 8.0) * 0.5 + 0.5;
    pattern = pow(pattern, 0.3);
    vec3 baseColor = vec3(0.0, 0.0, 0.0);
    vec3 veinColor = vec3(0.6, 0.6, 0.6);
    
    return mix(veinColor, baseColor, pattern);
}

// exp curve startin at 1 at p1 and falling to 0 at p0, alpha sets speed of falloff
float exp_falloff(in float x, in float d0, in float d1, in float alpha)
{
  float f0 = exp(-alpha * (d0-d1));
  return (exp(-alpha * (x - d1)) - f0)  / (1.0 - f0);
}

vec3 color_for_rm_pos(vec3 p, vec3 ro)
{
  bool above_plane = p.y > (plane_height + 0.9);
    vec3 marble_coord = p;
    folding(marble_coord);
    vec3 ball = cone_tint(p);
    vec3 marbleColor = marbleTexture(marble_coord * 0.2) * 0.2 + ball;
    
    vec3 normal = getNormal(p, 0.01);
    vec3 lightPosition = vec3(24.0, 24.0, 23.0);
    vec3 lightDirection = normalize(lightPosition - p);
    vec3 viewDirection = normalize(ro - p);

    float diffuseDot = dot(normal, lightDirection) * 0.5 + 0.5;
    float diffuseMax = max(0.0, dot(normal, lightDirection));
    float diffuseMix = mix(diffuseDot, diffuseMax, 0.8);

    vec3 halfVector = normalize(lightDirection + viewDirection);
    float blinnSpecular = pow(max(dot(normal, halfVector), 0.0), 30.0);
    float shadows = softShadows(p, lightDirection, 0.01, 60.0, 90.0);

    // Combine diffuse and specular
    marbleColor = above_plane ? marbleColor : vec3(0.1);
    vec3 diffuseComponent = marbleColor * diffuseMix * (0.2 + 0.7 * shadows);
    vec3 specularComponent = vec3(1.1, 0.99, 0.99) * blinnSpecular * shadows;
    
    return diffuseComponent + specularComponent * 1.0;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 uv = gl_FragCoord.xy / iResolution.xy;
  uv -= 0.5;
  uv.x *= iResolution.x / iResolution.y;

  vec3 ro = vec3(0.0, 0.0, 36.0);
  vec3 rd = normalize(vec3(uv, -1.0));
  float view_rot_x = 0.125 * (1.0 + sin(iTime * 0.2));
  ro = rot(ro, vec3(1.0, 0.0, 0.0), view_rot_x);
  rd = rot(rd, vec3(1.0, 0.0, 0.0), view_rot_x);
  float view_rot_y = 0.25 * sin(iTime * 0.13256);
  ro = rot(ro, vec3(0.0, 1.0, 0.0), view_rot_y);
  rd = rot(rd, vec3(0.0, 1.0, 0.0), view_rot_y);

  float d = raymarch(ro, rd);
  vec3 p = ro + rd * d;

  vec3 color = vec3(0.0); //mix(vec3(0.1), vec3(0.0), uv.y * 3.09 + 1.0);

  if (d < MAX_DIST) {
    vec3 normal = getNormal(p, 0.001);
    vec3 viewDirection = normalize(ro - p);

    color = color_for_rm_pos(p, ro);

    // 

      vec3 reflected_rd = reflect(rd, normal);
      float d_refl = raymarch(p + normal * 0.01, reflected_rd);
      vec3 p_refl = p + reflected_rd * d_refl;
      color = mix(color, color_for_rm_pos(p_refl, reflected_rd), 0.3);

    // float fog = 0.6 * clamp(exp_falloff(length(p.xy) / 5.0 * length(p-ro), 20.0, 70.0, -0.03), 0.0, 1.0);
    // color = mix(color, vec3(0.01, 0.01, 0.03), fog);
  }
  color = sqrt(color)*1.2;
  fragColor = vec4(color, 1.0);
}
