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

#define MAX_STEPS 300
#define MAX_DIST 440.0
#define SURFACE_DIST 0.01
#define INVRT3 0.5773502691896258
#define rot(P,A,a) ( mix( A*dot(P,A), P, cos(a) ) + sin(a)*cross(P,A))
const vec3 room_dims = vec3(55.0, 30.0, 70.0);
const vec3 GOLD = vec3(0.94, 0.95, 1.0);
const vec3 DEBUG_COLOR = vec3(1.0, 0.0, 1.0);
const vec3 lightPosition = vec3(0.0, 0.0, -259.0);
const vec3 wall_light_pos = vec3(51.0, 0.5, 0.0);
const vec3 wall_light_color = vec3(1.3, 3.8, 3.3);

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

const float scale = 6.0;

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
    float box_len = 8.0;
    float d = sdBox(p0 - vec3(0.0, 0.0, box_len+0.07), vec3(box_x, box_y, box_len)) - 0.02;

    // cylinder subtracted from box
    float r = 1.5;
    vec2 pc = vec2(box_x, box_y) * 0.5;
    vec2 n = normalize(pc.yx);
    vec2 c = pc + n * sqrt(r*r - length(pc*pc));

    // rotate the cylinder around the axis pointing toward the lower right corner of box
    float angle  = (1.0 + sin(iTime * 0.5)) * PI / 83.0;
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
    n = mix(n, -n, m*m);
    p0 = mirror_plane(p0, n);

    vec3 p_iter = p0;




        d = min(d, sdfArrowHead(p_iter, 1.2));

    // a few cylindrical holes

    float d_hole_corner = length(p0.xz - vec2(-0.6, 0.6)) - 0.5;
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

bool is_room(vec3 p)
{
    float d_room = -sdBox(p, room_dims) + 0.1;
    return d_room < 10.1;
}

bool outside_room(vec3 p)
{
    float d_room = sdBox(p, room_dims);
    return d_room > 0.1;
}

float sdfLight(vec3 p)
{
    p.x = abs(p.x);
    float spacing = 21.0;
    p.z = fract(p.z / spacing) * spacing - spacing * 0.5;
    return max(sdBox(p - wall_light_pos, vec3(0.1, 4.0, 4.0)), -sdBox(p - wall_light_pos, vec3(0.2, 3.5, 3.5))) - 0.03;
}

vec3 tint(vec3 p)
{
   if(outside_room(p))
       return vec3(3.0, 2.8, 2.3);

    vec3 CYAN = vec3(0.3, 0.85, 0.9);

    float checksize = 0.05;
    float tile_coord = floor(p.x * checksize) + floor(p.y * checksize) + floor(p.z * checksize);
    bool stripe = mod(tile_coord, 2.0) < 1.0;
    if (stripe)
      return CYAN;
    return vec3(0.2);
}

float scene(vec3 p) {
    float d_room = -sdBox(p, room_dims) + 0.07;
    // door in the x wall
    float d_door = sdBox(p - vec3(0.0, -room_dims.y + 25.0, -room_dims.z - 100.0), vec3(8.0, 25.0, 200.5));
    d_room = max(d_room, -d_door);
    float d_light = sdfLight(p);

    p = p / scale;
    folding(p);
    float d_shape = sdfShuriken(p) * scale;
    //float d_shape = sdSphere(p, 5.0); // DEBUG
    d_shape = min(d_shape, d_light);
    return min(d_shape, d_room);
}

float softShadows(vec3 ro, vec3 rd, float mint, float maxt, float k) {
  float resultingShadowColor = 1.0;
  float t = mint;
  for (int i = 0; i < 80 && t < maxt; i++) {
    float h = scene(ro + rd * t) + 0.05;
    if (h < SURFACE_DIST)
      return 0.0;
    resultingShadowColor = min(resultingShadowColor, k * h / t);
    t += h;
  }
  return resultingShadowColor;
}

float raymarch(vec3 ro, vec3 rd, bool inside) {
  float dO = 0.0;

  for (int i = 0; i < MAX_STEPS; i++) {
    vec3 p = ro + rd * dO;
    float dS = inside ? -scene(p) : scene(p);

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

// Get color at a raymarched position that hit the room walls
vec3 color_for_rm_pos(vec3 p, vec3 ro)
{
    if (!is_room(p)) {
      return DEBUG_COLOR;
    }
    float d_light = sdfLight(p);
    if(d_light < 3.0)
    {
      // TODO create a white hot center
      // get the center of the light by marching towards the middle of the light???

      return  wall_light_color;
    }

    vec3 object_color = tint(p);
    
    vec3 normal = getNormal(p, 0.01);
    vec3 lightDirection = normalize(lightPosition - p);
    vec3 viewDirection = normalize(ro - p);

    float diffuseDot = dot(normal, lightDirection) * 0.5 + 0.5;
    float diffuseMax = max(0.0, dot(normal, lightDirection));
    float diffuseMix = mix(diffuseDot, diffuseMax, 0.8);

    vec3 halfVector = normalize(lightDirection + viewDirection);
    float blinnSpecular = pow(max(dot(normal, halfVector), 0.0), 40.0);
    float shadows = softShadows(p, lightDirection, 0.1, 300.0,40.0);
    vec3 diffuseComponent = object_color * diffuseMix * (0.14 + 0.9 * shadows);
    vec3 specularComponent = vec3(1.1, 0.99, 0.99) * blinnSpecular * shadows;

    // illumination of walls by the wall light
    diffuseComponent += object_color * wall_light_color / pow(d_light, 1.6);
    // glow around wall light
    diffuseComponent += 2.0 * wall_light_color / pow(d_light, 2.0);
    
    return diffuseComponent * 0.6 + specularComponent * 0.8;
}

// A single iteration of refraction through the glass
// Returns the next hit point that the exit ray lands on
vec3 doRefraction(in vec3 p, in vec3 rd, in vec3 normal)
{
    float eta = 0.77; // glass IOR

    const int MAX_NUM_REFRACTIONS = 12;
    int ref_count = 0;

    while (!is_room(p))
    {
      // REFRACT
      vec3 refracted_rd = refract(normalize(rd), normal, eta);

      // march again inside the glass
      float d_refr = raymarch(p - normal * SURFACE_DIST * 2.0, refracted_rd, true);
      // find the exit point
      vec3 p_refr = p + refracted_rd * d_refr;
      // get the normal at the exit point
      vec3 normal_exit = -getNormal(p_refr, 0.01);

      // refract when exiting the glass
      vec3 exit_refracted_rd = refract(normalize(refracted_rd), normal_exit, eta);

      // march outwards from the exit point
      float d_exit_refr = raymarch(p_refr - normal_exit * SURFACE_DIST * 4.0, exit_refracted_rd, false);
      
      // new position in scene, it could be another piece of glass
      p = p_refr + exit_refracted_rd * d_exit_refr;

      ref_count++;
      if (ref_count >= MAX_NUM_REFRACTIONS)
      {
          // we are trapped - just follow the exit ray out
          // TODO intersec the ray with the room
          p = p_refr + exit_refracted_rd * room_dims.x * 3.0;
          break;
      }

      // new ray direction
      rd = exit_refracted_rd;
      // new normal
      normal = getNormal(p, 0.01);
    }
    return p;
}
float fresnelSchlick(float cosTheta, float F0)
{
    return F0 + (1.0 - F0) * pow(1.0 - cosTheta, 5.0);
}
void addReflections(inout vec3 color, in vec3 p, in vec3 rd, in vec3 normal)
{
  // set reflectivity amount according to angle of incidence
  // lower angles = more reflection = closer dot is to 0

  const int MAX_NUM_REFLS = 3;
  for (int i = 0; i < MAX_NUM_REFLS; i++)
  {
      // REFLECT
    float cosTheta = max(dot(normal, normalize(-rd)), 0.0);
    float F0 = 0.04; // for glass-air interface
    float reflectance = fresnelSchlick(cosTheta, F0);
    vec3 reflected_rd = reflect(rd, normal);
    float d_refl = raymarch(p + normal * SURFACE_DIST, reflected_rd, false);
    vec3 p_refl = p + reflected_rd * d_refl;
    if (is_room(p_refl))
    {
      color = mix(color, color_for_rm_pos(p_refl, reflected_rd), reflectance);
      break;
    }
    p = p_refl;
    normal = getNormal(p, 0.01);
    rd = reflected_rd;
  }
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 uv = gl_FragCoord.xy / iResolution.xy;
  uv -= 0.5;
  uv.x *= iResolution.x / iResolution.y;

  vec3 ro = vec3(0.0, 0.0, 50.0);
  vec3 rd = normalize(vec3(uv,-1.0));

  float view_rot_x = 0.25 * (0.7 + sin(iTime * 0.2));
  ro = rot(ro, vec3(1.0, 0.0, 0.0), view_rot_x);
  rd = rot(rd, vec3(1.0, 0.0, 0.0), view_rot_x);
  float view_rot_y = 1.7 * sin(iTime * 0.07256);
  ro = rot(ro, vec3(0.0, 1.0, 0.0), view_rot_y);
  rd = rot(rd, vec3(0.0, 1.0, 0.0), view_rot_y);

  float d = raymarch(ro, rd, false);
  vec3 p = ro + rd * d;

  vec3 color = color_for_rm_pos(p, rd);

  float d_room = -sdBox(p, room_dims) + 0.1;
  float d_light = sdfLight(p);
  if (d_light < 0.1)
  {
    color = wall_light_color;
  }
  else
  {
    if (d < MAX_DIST && d_room > 0.1) {
      vec3 normal = getNormal(p, 0.005);
      vec3 viewDirection = normalize(ro - p);

      vec3 p_exit_refr = doRefraction(p, rd, normal);
      color = color_for_rm_pos(p_exit_refr, ro);

      addReflections(color, p, rd, normal);
    }
  }
  color = sqrt(color)*1.1;
  fragColor = vec4(color, 1.0);
}
