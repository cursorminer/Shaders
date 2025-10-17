#define MAX_STEPS 500
#define MAX_DIST 140.0
#define SURFACE_DIST 0.001
#define PI 3.14159265359
#define CYCLE_TIME 1.8
#define CUBE_SIZE 0.2
#define RT2 1.41421356237
#define ROUNDNESS 0.003
#define ROTATION_ON 1
const float IRT3 = 0.5773502691896258;
const float RT3 = 1.7320508075688772;
const float HEX_SIDE = 0.8164965809277261; // sqrt(2/3)

float sdSphere(vec3 p, float s) {
  return length(p) - s;
}

float sdBox( vec3 p, vec3 b )
{
  vec3 q = abs(p) - b;
  return length(max(q,0.0)) + min(max(q.x,max(q.y,q.z)),0.0);
}

// cubic polynomial IQ's smooth min
float smin( float a, float b, float k )
{
    k *= 6.0;
    float h = max( k-abs(a-b), 0.0 )/k;
    return min(a,b) - h*h*h*k*(1.0/6.0);
}

mat3 rotationMatrix(float angle, vec3 axis) {
  float c = cos(angle);
  float s = sin(angle);
  float oc = 1.0 - c;

  return mat3(oc * axis.x * axis.x + c, oc * axis.x * axis.y - s * axis.z, oc * axis.x * axis.z + s * axis.y,
              oc * axis.x * axis.y + s * axis.z, oc * axis.y * axis.y + c, oc * axis.y * axis.z - s * axis.x,
              oc * axis.x * axis.z - s * axis.y, oc * axis.y * axis.z + s * axis.x, oc * axis.z * axis.z + c);
}

struct AlternatingTime
{
    float timeA;
    float timeB;
    bool which;
};

// Time that halts every CYCLE_TIME seconds for CYCLE_TIME seconds
AlternatingTime alternating_time(float ts)
{
  float norm_time = ts / CYCLE_TIME;
  float time_cycle = floor(norm_time);
  int time_cycle_int = int(time_cycle);
  float phase = fract(norm_time);
  phase = smoothstep(0.0, 1.0, phase); 
    
  int half_step_A = (time_cycle_int + 1) / 2;
  int half_step_B = time_cycle_int / 2;

  bool flip = (time_cycle_int % 2 == 1);

  float timeA = flip ? CYCLE_TIME * float(half_step_A) : CYCLE_TIME * (float(half_step_A) + phase);
  float timeB = !flip ? CYCLE_TIME * float(half_step_B) : CYCLE_TIME * (float(half_step_B) + phase);

  return AlternatingTime(timeA, timeB, !flip);
}

float extrusion( in vec3 p, in vec2 size, in float h)
{
    float d = MAX_DIST; // sdRhombus(p.xy , size);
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
// TODO this can be hard coded, if there were some way to 
// print the numbers out!
  mat3 r45 = rotationMatrix(-PI / 4.0, vec3(0.0, 1.0, 0.0));

  float diag_tilt = -acos(sqrt(2.0)/sqrt(3.0));
  mat3 rtilt = rotationMatrix(diag_tilt, normalize(vec3(-1.0, 0.0, 1.0)));

  return rtilt * r45;
}

vec3 cornerToViewerRot(in vec3 p)
{
  return cornerToViewerRotMat() * p;
}

float scene_cube(vec3 p0, float time) {

  p0 = cornerToViewerRot(p0);

  if (ROTATION_ON == 1) 
  { 
    float norm_time = time / CYCLE_TIME;
    int time_cycle_int = int(floor(norm_time));

    float direction = 1.0;
    if (time_cycle_int % 2 == 1)
      direction *= -1.0; // flip direction every other cycle

    vec3 axis = normalize(vec3(1.0, -1.0, 1.0));

    if (time_cycle_int % 3 == 1)
      axis = normalize(vec3(-1.0, 1.0, 1.0));
    else if (time_cycle_int % 3 == 2)
      axis = normalize(vec3(1.0, 1.0, -1.0));

    float angle = direction * time * PI * 0.6666666 / CYCLE_TIME;
    p0 = rotationMatrix(angle, axis) * p0; 
  }

  return sdBox(p0, vec3(CUBE_SIZE)) - ROUNDNESS;
}

float six_cubes(vec3 p0, float cube_time, bool which)
{
  vec3 vec_to_next_cube = vec3(RT2 * CUBE_SIZE, 3.0 * HEX_SIDE * CUBE_SIZE, 0.0);

  // middle cube
  float d0 = scene_cube(p0, cube_time);
  // top right and left
  float d1 = scene_cube(p0 + vec_to_next_cube, cube_time);
  vec_to_next_cube.x *= -1.0;
  float d2 = scene_cube(p0 + vec_to_next_cube, cube_time);

// bottom right and left, if flipping we need to shift up two levels
  vec_to_next_cube.y *= -1.0;
  float d3 = scene_cube(p0 + vec_to_next_cube, cube_time);
  vec_to_next_cube.x *= -1.0;
  float d4 = scene_cube(p0 + vec_to_next_cube, cube_time);

  // do the left and right ones just in case
  vec_to_next_cube = vec3(2.0 * RT2 * CUBE_SIZE, 0.0, 0.0);
  float d5 = scene_cube(p0 - vec_to_next_cube, cube_time);
  float d6 = scene_cube(p0 + vec_to_next_cube, cube_time);

  float d = min(d0, d1);
  d = smin(d, d2, ROUNDNESS * 0.1);
  d = smin(d, d3, ROUNDNESS * 0.1);
  d = smin(d, d4, ROUNDNESS * 0.1);
  d = smin(d, d5, ROUNDNESS * 0.1);
  d = smin(d, d6, ROUNDNESS * 0.1);
  return d;
}

ObjData scene(vec3 p0, AlternatingTime at) {
  int oid = -1;
  float d = MAX_DIST;

  if (at.which)
  //if (true)
  {
    oid = 1;
     d = six_cubes(p0, at.timeA, at.which);
  }
  else
  {
    d = six_cubes(p0, at.timeB, at.which);
  }

  return ObjData(d, oid);
}

ObjData raymarch(vec3 ro, vec3 rd, AlternatingTime at) {
  float dO = 0.0;
  ObjData scene_result = ObjData(MAX_DIST, -1);

  for (int i = 0; i < MAX_STEPS; i++) {
    vec3 p = ro + rd * dO;
    scene_result = scene(p, at);
    float dS = scene_result.d;

    dO += dS;

    if (dO > MAX_DIST || abs(dS) < SURFACE_DIST) {
      scene_result.d = dO;
      break;
    }
  }
  return scene_result;
}

vec3 getNormal(vec3 p, AlternatingTime at) {
  // very small diff because otherwise joins of rhombuses look pixelly
  vec2 e = vec2(.00001, 0);

  vec3 n =
      scene(p, at).d - vec3(scene(p - e.xyy, at).d, scene(p - e.yxy, at).d, scene(p - e.yyx, at).d);

  return normalize(n);
}

vec3 lightingForNormal(vec3 normal, AlternatingTime at) {
  vec3 lightDirection1 = normalize(vec3(1.0, 2.0, 0.2));
  float diffuseDot = dot(normal, lightDirection1) * 0.5 + 0.5;
  return diffuseDot * vec3(1.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {

  vec2 uv = 2.0 * (fragCoord - 0.5 * iResolution.xy) / iResolution.y;
  AlternatingTime at = alternating_time(iTime);


  float scale = 1.0 + 0.6 * sin(iTime * 0.2 + PI);
  uv *= scale;

  if (!at.which)
  {
    uv.xy = -uv.xy;
    uv.y += 2.0 * HEX_SIDE * CUBE_SIZE;
  }
  // TODO tile the pattern by the cube width horizontally and 3*hex_side vertically
  float cube_width = RT2 * 2.0 * CUBE_SIZE;
  uv.x = mod(uv.x + cube_width * 0.5, cube_width) - cube_width * 0.5;
  float hex_side_3 = 6.0 * HEX_SIDE * CUBE_SIZE;
  uv.y = mod(uv.y + hex_side_3 * 0.5, hex_side_3) - hex_side_3 * 0.5;

  // we are loooking toward the origin, in negative z direction
  vec3 ro = vec3(uv, 1.0);
  vec3 rd = normalize(vec3(0.0, 0.0, -1.0));


  ObjData raymarchData = raymarch(ro, rd, at);
  vec3 p = ro + rd * raymarchData.d;

  vec3 color = vec3(0.01);


  if (raymarchData.d < MAX_DIST) {
    vec3 normal = getNormal(p, at);
    color = vec3(1.0) * lightingForNormal(normal, at);
  }

  fragColor = vec4(color, 1.0);
}