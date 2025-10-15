#define x_speed 0.262
#define z_speed 0.3362
#define MAX_STEPS 500
#define MAX_DIST 140.0
#define SURFACE_DIST 0.0001
#define PI 3.14159265359
#define STOP_TIME 2.0
#define CUBE_SIZE 0.25
#define INV_RT2 0.70710678118
#define RT2 1.41421356237
#define CUBE_ROUNDNESS 0.0001
#define RHOMBUS_ROUNDNESS 0.0001

float sdSphere(vec3 p, float radius) {
  return length(p) - radius;
}

float sdBox( vec3 p, vec3 b )
{
  vec3 q = abs(p) - b;
  return length(max(q,0.0)) + min(max(q.x,max(q.y,q.z)),0.0);
}

mat3 rotationMatrix(float angle, vec3 axis) {
  float c = cos(angle);
  float s = sin(angle);
  float oc = 1.0 - c;

  return mat3(oc * axis.x * axis.x + c, oc * axis.x * axis.y - s * axis.z, oc * axis.x * axis.z + s * axis.y,
              oc * axis.x * axis.y + s * axis.z, oc * axis.y * axis.y + c, oc * axis.y * axis.z - s * axis.x,
              oc * axis.x * axis.z - s * axis.y, oc * axis.y * axis.z + s * axis.x, oc * axis.z * axis.z + c);
}

// repeating mirror function:
// with 2 mirrors at m1 and m2
float mirror_repeat(float x, float m1, float m2) 
{
  float ph = fract((x - m1) / (2.0 * (m2 - m1)));
  return min(ph, 1.0 - ph) * 2.0 * (m2 - m1);
}

struct AlternatingTime
{
    float timeA;
    float timeB;
    bool which;
};

// halt every STOP_TIME seconds for STOP_TIME seconds
AlternatingTime alternating_time(float ts)
{
    float time_cycle = floor(ts / STOP_TIME);
    int time_cycle_int = int(floor(time_cycle));
    int half_cycle = time_cycle_int / 2;
    float steps_subtract = STOP_TIME * float(half_cycle);
    float steps = STOP_TIME * float(half_cycle + 1);
    bool flip = (time_cycle_int % 2 == 1);
    float timeA = flip ? steps : ts - steps_subtract;
    float timeB = flip ? ts - float(steps_subtract) - STOP_TIME : float(steps - STOP_TIME);

    return AlternatingTime(timeA, timeB, !flip);
}

// IQ stuff
float ndot(vec2 a, vec2 b ) { return a.x*b.x - a.y*b.y; }
float sdRhombus( in vec2 p, in vec2 b ) 
{
    p = abs(p);
    float h = clamp( ndot(b-2.0*p,b)/dot(b,b), -1.0, 1.0 );
    float d = length( p-0.5*b*vec2(1.0-h,1.0+h) );
    return d * sign( p.x*b.y + p.y*b.x - b.x*b.y );
}


float rhomExtrusion( in vec3 p, in vec2 size, in float h)
{
    float d = sdRhombus(p.xy , size);
    vec2 w = vec2( d, abs(p.z) - h );
    return min(max(w.x,w.y),0.0) + length(max(w,0.0));
}

struct ObjData
{
    float d;
    int id;
};

mat3 cornerToViewerRotMat()
{
  mat3 r45 = rotationMatrix(-PI / 4.0, vec3(0.0, 1.0, 0.0));

  float diag_tilt = -acos(sqrt(2.0)/sqrt(3.0));
  mat3 rtilt = rotationMatrix(diag_tilt, normalize(vec3(-1.0, 0.0, 1.0)));

  return rtilt * r45;
}

// TODO this can be hard coded, if there were some way to 
// print the numbers out!
vec3 cornerToViewerRot(in vec3 p)
{
  return cornerToViewerRotMat() * p;
}

// to find out where a normal ends up we need the inverse of the 
// coordinate rotation matrix (right?)
vec3 normalRotMat(in vec3 p)
{
  mat3 rot_inv = inverse(cornerToViewerRotMat());
  return rot_inv * p;
}

float scene_cube(vec3 p0, float time) {

  p0 = cornerToViewerRot(p0);

  float angle = time * PI * 0.6666666 / STOP_TIME;
  p0 = rotationMatrix(angle, normalize(vec3(1.0, -1.0, 1.0))) * p0; 

  return sdBox(p0, vec3(CUBE_SIZE)) - CUBE_ROUNDNESS;
}

// this scene contains three rhombuses, that replace the faces of the cube
// but they are flat
ObjData scene_rhom(vec3 p, float time) {
  // triplicate the xy coordinates around 0,0
  float theta = atan(p.y, p.x);
  float offset = PI / 6.0;
  float rep_angle = mod(theta - offset, 2.0 * PI / 3.0);
  int which = int(3.0 + floor((theta - offset) / (2.0 * PI / 3.0))) % 3;

  float r = length(p.xy);
  p.x = cos(rep_angle + offset) * r;
  p.y = sin(rep_angle + offset) * r;
  float cube_diagonal = RT2 * CUBE_SIZE;
  float cube_diagonal_tilted = cube_diagonal / sqrt(3.0);
  vec2 rhom_size = vec2(cube_diagonal, cube_diagonal_tilted);
  // top rhombus
  vec3 p0 = p;
  p0.y -= cube_diagonal_tilted;
  
  // rotate top one around x axis
  float angle = time * PI / STOP_TIME;
  p0 = rotationMatrix(angle, normalize(vec3(1.0, 0.0, 0.0))) * p0;
  
  vec3 center = vec3(0.0, 0.0, 0.0);
  float r0 = rhomExtrusion(p0 - center, rhom_size, 0.01) - RHOMBUS_ROUNDNESS;

  return ObjData(r0, which);
}

ObjData scene(vec3 p0) {
  float d = MAX_DIST;
  AlternatingTime at = alternating_time(iTime);
  float cube_time = at.timeA;
  float rhom_time = at.timeB;

  int oid = -1;

  if (at.which)
  //if (true)
  { 
    d = scene_cube(p0, cube_time);
    oid = 3;
  }
  else 
  {
    ObjData rhom = scene_rhom(p0, rhom_time);
    d = rhom.d;
    oid = rhom.id;
  }
  return ObjData(d, oid);
}

// cheap ambient occlusion, mainly for where the rhombuses meet
float calcAO( in vec3 pos, in vec3 nor )
{
    float occ = 0.0;
    float sca = 1.0;
    for( int i=0; i<5; i++ )
    {
        float a = float(i) / 5.0;
        vec3 dir = normalize(vec3(0.0, 1.0, 0.0) + vec3(sin(a * 6.283185), cos(a * 6.283185), 0.0));
        float d = scene(pos + dir * 0.1).d;
        occ += max(0.0, dot(nor, dir)) * d;
        sca *= 0.95;
    }
    return occ;
}

ObjData raymarch(vec3 ro, vec3 rd) {
  float dO = 0.0;
  ObjData scene_result = ObjData(MAX_DIST, -1);

  for (int i = 0; i < MAX_STEPS; i++) {
    vec3 p = ro + rd * dO;
    scene_result = scene(p);
    float dS = scene_result.d;

    dO += dS;

    if (dO > MAX_DIST || abs(dS) < SURFACE_DIST) {
      scene_result.d = dO;
      break;
    }
  }
  return scene_result;
}

vec3 getNormal(vec3 p) {
  vec2 e = vec2(.001, 0);

  vec3 n =
      scene(p).d - vec3(scene(p - e.xyy).d, scene(p - e.yxy).d, scene(p - e.yyx).d);

  return normalize(n);
}

vec3 lightingForNormal(vec3 normal) {
  vec3 lightDirection1 = normalize(vec3(1.0, 2.0, 0.2));
  // the direction TO the light from the point on the surface
  // (-ve z means the light is shining TOWARD the surface from the front)

  float diffuseDot = dot(normal, lightDirection1) * 0.5 + 0.5;

  // assume white light
  return diffuseDot * vec3(1.0);
}

vec3 getObjColor(int id) {
  // this is the lighting color for a flat surface facing us
  // the flat rhombuses will be lit (multiplied) by this color
  // so then we need to divice the face color by it
  // to get the needed color for the rhombus
  vec3 flatcolor = lightingForNormal(vec3(0.0, 0.0, 1.0));

  // the top normal is the +y rotated by the cube rotation
  vec3 top_normal = normalRotMat(vec3(0.0, 1.0, 0.0));
  // the left normal is the z rotated by the cube rotation
  vec3 left_normal = normalRotMat(normalize(vec3(0.0, 0.0, 1.0)));
  // the right normal is the +x rotated by the cube rotation
  vec3 right_normal = normalRotMat(normalize(vec3(1.0, 0.0, 0.0)));

  if (id == 0) return lightingForNormal(top_normal) / flatcolor;
  if (id == 1) return lightingForNormal(left_normal) / flatcolor;
  if (id == 2) return lightingForNormal(right_normal) / flatcolor;
  // cube is white
  return vec3(1.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 uv = gl_FragCoord.xy / iResolution.xy;
  uv -= 0.5;
  uv.x *= iResolution.x / iResolution.y;

  // we are loooking toward the origin, in negative z direction
  vec3 ro = vec3(uv, 1.0);
  vec3 rd = normalize(vec3(0.0, 0.0, -1.0));

  ObjData raymarchData = raymarch(ro, rd);
  vec3 p = ro + rd * raymarchData.d;

  vec3 color = vec3(0.01);


  if (raymarchData.d < MAX_DIST) {
    vec3 normal = getNormal(p);

    vec3 objColor = getObjColor(raymarchData.id);

    color = objColor * lightingForNormal(normal);
  }

  fragColor = vec4(color, 1.0);
}