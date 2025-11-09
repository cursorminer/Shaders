#define PI 3.14159265
#define TAU 6.28318530718

#define x_speed 0.262
#define minirot_speed 0.3362

#define x_slow_spin 0.1
#define z_slow_spin 0.1182

const vec2 cone_angle = vec2(cos(PI * 0.125), sin(PI * 0.125));
#define cone_height 0.5
#define connector_thickness 0.02
#define softness 0.1

#define ripple_height 0.1

#define NUM_ITERS 1
#define MAX_STEPS 300
#define MAX_DIST 240.0
#define SURFACE_DIST 0.001
#define INVRT3 0.5773502691896258
#define rot(P,A,a) ( mix( A*dot(P,A), P, cos(a) ) + sin(a)*cross(P,A))
const vec3 room_dims = vec3(40.0, 30.0, 70.0);
const vec3 GOLD = vec3(1.0, 0.8, 0.2);
const vec3 lightPosition = vec3(-7.0, 26.0, -19.0);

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

// Normals of planes for reflections
const vec3 n1 = normalize(vec3(1.0, -1.0, 0.0));
const vec3 n2 = normalize(vec3(-1.0, 0.0, 1.0));
// the other 3 are just x,y,z 

const float scale = 9.0;

void reflectPlane(inout vec3 p, vec3 n) {
    float d = dot(p, n);
    vec3 ref_p = p - 2.0 * d * n;
    if (d > 0.0)
        p = ref_p;
}

// mirror around a plane
vec3 mirror_plane(vec3 p, vec3 normal) {
  float dist = dot(p, normal);// distance from the point to the plane
  if (dist < 0.0)
    return p;
  return p - 2.0 * dist * normal;
}

float sdSphere(vec3 p, float radius) {
  return length(p) - radius;
}

mat3 rotationMatrix(float angle, vec3 axis) {
  float c = cos(angle);
  float s = sin(angle);
  float oc = 1.0 - c;

  return mat3(oc * axis.x * axis.x + c, oc * axis.x * axis.y - s * axis.z, oc * axis.x * axis.z + s * axis.y,
              oc * axis.x * axis.y + s * axis.z, oc * axis.y * axis.y + c, oc * axis.y * axis.z - s * axis.x,
              oc * axis.x * axis.z - s * axis.y, oc * axis.y * axis.z + s * axis.x, oc * axis.z * axis.z + c);
}

float sdCone( vec3 p, vec2 c, float h )
{
  float q = length(p.xz);
  return max(dot(c.xy,vec2(q,p.y)),-h-p.y);
}

float sdBox( vec3 p, vec3 b )
{
  vec3 q = abs(p) - b;
  return length(max(q,0.0)) + min(max(q.x,max(q.y,q.z)),0.0);
}

float sdfCylinderZ(vec3 p, vec2 c, float r) { 
    return length(p.xy - c) - r;
}

float sdfArrowHead(in vec3 p0, in float scale)
{
    p0 /= scale;
    p0.xy = abs(p0.xy);

    float box_x = 1.0;
    float box_y = 0.25;
    float box_len = 3.0;
    float d = sdBox(p0 - vec3(0.0, 0.0, box_len+0.07), vec3(box_x, box_y, box_len)) - 0.02;

    // cylinder subtracted from box
    float r = 2.0;
    vec2 pc = vec2(box_x, box_y) * 0.5;
    vec2 n = normalize(pc.yx);
    vec2 c = pc + n * sqrt(r*r - length(pc*pc));

    // rotate the cylinder around the axis pointing toward the lower right corner of box
    float angle  = (1.0 + sin(iTime * 0.5)) * PI / 23.0;
    mat3 rot = rotationMatrix(angle, normalize(vec3(box_x, -box_y, 0.0)));
    p0 = rot * p0;
    float d_cyl = sdfCylinderZ(p0, c, r);

    d = max(d, -d_cyl);
    return d * scale;
}

float sdfShuriken(in vec3 p0)
{
    float d = MAX_DIST;
    p0.x = -abs(p0.x);
    p0.z = abs(p0.z);
    float m = 0.5 * sin(iTime * 0.5) + 0.5;
    vec3 n = normalize(vec3(1.0, 0.0, 1.0));
    n = mix(n, -n, m);
    p0 = mirror_plane(p0, n);

    vec3 p_iter = p0;

    float shift = 2.0;
    float scale = 1.0;
    float shift_reduction = 0.55;
    float scale_reduction = 0.75;
    const int NUM_ITER = 3;
    for (int i = 0; i < NUM_ITER; i++)
    {
        d = min(d, sdfArrowHead(p_iter, scale));

        p_iter = p_iter - vec3(0.0, 0.0, shift);
        shift *= shift_reduction;
        scale *= scale_reduction;
        p_iter *= rotationMatrix(iTime * minirot_speed, normalize(vec3(1.0, 1.5, 0.3)));
    }

    // a few cylindrical holes
    float d_hole_center = length(p0.xz) - 0.3;
    d = max(d, -d_hole_center);
    float d_hole_corner = length(p0.xz - vec2(-0.6, 0.6)) - 0.4;
    d = max(d, -d_hole_corner);
    
    return d - 0.03;
}

void folding(inout vec3 p)
{
    p = abs(p);

    reflectPlane(p, -n1);
    reflectPlane(p, -n2);
    reflectPlane(p, -n1);
}

vec3 tint(vec3 p)
{
    float d_room = -sdBox(p, room_dims) + 0.1;
    if (d_room < 0.01)
      return vec3(0.03, 0.02, 0.0);
    return GOLD;
}


float scene(vec3 p) {
    float d_room = -sdBox(p, room_dims) + 5.92;

    p = p / scale;

    folding(p);
    folding(p);
    
    float d_shape = 0.9 * sdfShuriken(p) * scale;
    return min(d_shape, d_room);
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

vec3 color_for_rm_pos(vec3 p, vec3 ro)
{
    vec3 object_color = tint(p);
    
    vec3 normal = getNormal(p, 0.01);
    vec3 lightDirection = normalize(lightPosition - p);
    vec3 viewDirection = normalize(ro - p);

    float diffuseDot = dot(normal, lightDirection) * 0.5 + 0.5;
    float diffuseMax = max(0.0, dot(normal, lightDirection));
    float diffuseMix = mix(diffuseDot, diffuseMax, 0.8);

    vec3 halfVector = normalize(lightDirection + viewDirection);
    float blinnSpecular = pow(max(dot(normal, halfVector), 0.0), 20.0);
    float shadows = softShadows(p, lightDirection, 0.01, 60.0, 90.0);

    vec3 diffuseComponent = object_color * diffuseMix * (0.2 + 0.7 * shadows);
    vec3 specularComponent = vec3(1.1, 0.99, 0.99) * blinnSpecular * shadows;
    
    return diffuseComponent + specularComponent * 1.0;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 uv = gl_FragCoord.xy / iResolution.xy;
  uv -= 0.5;
  uv.x *= iResolution.x / iResolution.y;

  vec3 ro = vec3(0.0, 0.0, 56.0);
  vec3 rd = normalize(vec3(uv, -1.0));
  float view_rot_x = 0.25 * (0.7 + sin(iTime * 0.2));
  ro = rot(ro, vec3(1.0, 0.0, 0.0), view_rot_x);
  rd = rot(rd, vec3(1.0, 0.0, 0.0), view_rot_x);
  float view_rot_y = 0.75 * sin(iTime * 0.13256);
  ro = rot(ro, vec3(0.0, 1.0, 0.0), view_rot_y);
  rd = rot(rd, vec3(0.0, 1.0, 0.0), view_rot_y);

  float d = raymarch(ro, rd);
  vec3 p = ro + rd * d;

  vec3 color = vec3(0);

  if (d < MAX_DIST) {
    vec3 normal = getNormal(p, 0.001);
    vec3 viewDirection = normalize(ro - p);

    float ref_amt = 0.8;

    color = vec3(0);

    const int NUM_REFLS = 3;
    for (int i = 0; i < NUM_REFLS; i++)
    {
      vec3 reflected_rd = reflect(rd, normal);
      float d_refl = raymarch(p + normal * 0.01, reflected_rd);
      vec3 p_refl = p + reflected_rd * d_refl;
      color = mix(color, color_for_rm_pos(p_refl, reflected_rd) * GOLD, ref_amt);
    }

  }
  color = sqrt(color)*1.3;
  fragColor = vec4(color, 1.0);
}
