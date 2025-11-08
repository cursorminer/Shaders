#define PI 3.14159265
#define TAU 6.28318530718

#define x_slow_spin 0.1
#define z_slow_spin 0.1182

const vec2 cone_angle = vec2(cos(PI * 0.125), sin(PI * 0.125));
#define cone_height 0.5
#define connector_thickness 0.05

#define plane_height -14.0
#define ripple_height 0.06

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

// Then 6 corners of the tet made from the center of the cube faces
const vec3 oct1 = vec3(1.0, 0.0, 0.0); //i
const vec3 oct2 = vec3(-1.0, 0.0, 0.0); //j
const vec3 oct3 = vec3(0.0, 1.0, 0.0); //k
const vec3 oct4 = vec3(0.0, -1.0, 0.0); //l
const vec3 oct5 = vec3(0.0, 0.0, 1.0); //m
const vec3 oct6 = vec3(0.0, 0.0, -1.0); //n

// The corners of a tetrahedron made from 4 of those cube corners,a,c,f,h
const vec3 tet1 = cube1; //a
const vec3 tet2 = cube3; //c
const vec3 tet3 = cube6; //f
const vec3 tet4 = cube8; //h

const float scale = 8.0;
const float scale_iter = 0.33333333333;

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



float softmin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}




float sdfCubeFrame(vec3 p) 
{
    // 12 lines joining the cube corners
    float d = sdCapsule(p, cube1, cube2, connector_thickness);
    d = min(d, sdCapsule(p, cube3, cube4, connector_thickness));
    d = min(d, sdCapsule(p, cube5, cube6, connector_thickness));
    d = min(d, sdCapsule(p, cube7, cube8, connector_thickness));
    d = min(d, sdCapsule(p, cube1, cube4, connector_thickness));
    d = min(d, sdCapsule(p, cube2, cube3, connector_thickness));
    d = min(d, sdCapsule(p, cube5, cube8, connector_thickness));
    d = min(d, sdCapsule(p, cube6, cube7, connector_thickness));
    d = min(d, sdCapsule(p, cube1, cube5, connector_thickness));
    d = min(d, sdCapsule(p, cube2, cube6, connector_thickness));
    d = min(d, sdCapsule(p, cube3, cube7, connector_thickness));
    d = min(d, sdCapsule(p, cube4, cube8, connector_thickness));

    // lines diagonal across faces
    d = min(d, sdCapsule(p, cube1, cube3, connector_thickness));
    d = min(d, sdCapsule(p, cube2, cube4, connector_thickness));
    d = min(d, sdCapsule(p, cube5, cube7, connector_thickness));
    d = min(d, sdCapsule(p, cube6, cube8, connector_thickness));
    d = min(d, sdCapsule(p, cube1, cube6, connector_thickness));
    d = min(d, sdCapsule(p, cube2, cube5, connector_thickness));
    d = min(d, sdCapsule(p, cube3, cube8, connector_thickness));
    d = min(d, sdCapsule(p, cube4, cube7, connector_thickness));
    d = min(d, sdCapsule(p, cube1, cube8, connector_thickness));
    d = min(d, sdCapsule(p, cube4, cube5, connector_thickness));
    d = min(d, sdCapsule(p, cube2, cube7, connector_thickness));
    d = min(d, sdCapsule(p, cube3, cube6, connector_thickness));
    return d;
}

float sdfTetrahedron(vec3 p) 
{
    // 6 lines joining the tet corners
    float d = sdCapsule(p, tet1, tet2, connector_thickness);
    d = min(d, sdCapsule(p, tet1, tet3, connector_thickness));
    d = min(d, sdCapsule(p, tet1, tet4, connector_thickness));
    d = min(d, sdCapsule(p, tet2, tet3, connector_thickness));
    d = min(d, sdCapsule(p, tet2, tet4, connector_thickness));
    d = min(d, sdCapsule(p, tet3, tet4, connector_thickness));
    return d;
}

float sdfOctahedron(vec3 p) 
{
    // 12 lines joining the octahedron corners
    float d = sdCapsule(p, oct1, oct3, connector_thickness * 0.6);
    d = min(d, sdCapsule(p, oct1, oct4, connector_thickness * 0.6));
    d = min(d, sdCapsule(p, oct1, oct5, connector_thickness * 0.6));
    d = min(d, sdCapsule(p, oct1, oct6, connector_thickness * 0.6));
    d = min(d, sdCapsule(p, oct2, oct3, connector_thickness * 0.6));
    d = min(d, sdCapsule(p, oct2, oct4, connector_thickness * 0.6));
    d = min(d, sdCapsule(p, oct2, oct5, connector_thickness * 0.6));
    d = min(d, sdCapsule(p, oct2, oct6, connector_thickness * 0.6));
    d = min(d, sdCapsule(p, oct3, oct5, connector_thickness * 0.6));
    d = min(d, sdCapsule(p, oct3, oct6, connector_thickness * 0.6));
    d = min(d, sdCapsule(p, oct4, oct5, connector_thickness * 0.6));
    d = min(d, sdCapsule(p, oct4, oct6, connector_thickness * 0.6));

    // lines from corners to center of faces

    return d;
}

vec3 tint(vec3 p)
{
    p = p / scale;
    float d_cube = sdfCubeFrame(p);
    //float d_tet = sdfTetrahedron(p);
    float d_oct = sdfOctahedron(p);

    if (d_cube < d_oct) {
        return vec3(1.0, 0.6, 0.1);
    } else {
        return vec3(0.2, 0.8, 1.0);
    }
}

float scene(vec3 p) {
    float d = MAX_DIST;

    // big ripples
    float big_ripples = ripple_height / (length(p.xz) + 0.2) * sin(length(p.xz) * 2.0 - iTime * 16.1);
    // little ripples
    float little_ripples = ripple_height * 0.3 / (pow(length(p.xz),2.0) + 0.1) * sin(length(p.xz) * 10.0 - iTime * 36.1);
    float d_plane = p.y - plane_height + big_ripples + little_ripples;

    p = p / scale;
    float d_cube = sdfCubeFrame(p);
    //float d_tet = sdfTetrahedron(p);
    float d_oct = sdfOctahedron(p);
    float d_shape = min(d_oct, d_cube) * scale;
    
    p = p / scale_iter;
    // cube that has corners in center of the faces of the octahedron
    float d_cube_smaller = sdfCubeFrame(p);
    float d_oct_smaller = sdfOctahedron(p);
    d_shape = min(d_shape, min(d_cube_smaller, d_oct_smaller) * scale * scale_iter);

    float soft = 0.02;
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

    vec3 marbleColor = marbleTexture(marble_coord * 0.2) * 0.4 + tint(p) * 0.8;
    
    vec3 normal = getNormal(p, 0.01);
    vec3 lightPosition = vec3(40.0, 40.0, 40.0);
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

  vec3 ro = vec3(0.0, 0.0, 56.0);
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
      color = mix(color, color_for_rm_pos(p_refl, reflected_rd), 0.2);

    // float fog = 0.6 * clamp(exp_falloff(length(p.xy) / 5.0 * length(p-ro), 20.0, 70.0, -0.03), 0.0, 1.0);
    // color = mix(color, vec3(0.01, 0.01, 0.03), fog);
  }
  color = sqrt(color)*1.2;
  fragColor = vec4(color, 1.0);
}
