#define MAX_STEPS 100
#define MAX_DIST 1.5
#define SURFACE_DIST 0.001

#define CYCLE_TIME 1.8
#define CUBE_SIZE 0.2
#define ROUNDNESS 0.003

#define ROTATION_ON 1

#define RT2 1.41421356237
#define PI 3.14159265359
#define PI2_3 2.09439510239 // 2*PI/3=120 degrees
#define RT2_3 0.8164965809277261 // sqrt(2/3)
#define RT3_INV 0.5773502691896257 // 1/sqrt(3)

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

mat3 cornerToViewerRotMat()
{
// TODO this can be hard coded, if there were some way to 
// print the numbers out!
  mat3 r45 = rotationMatrix(-PI / 4.0, vec3(0.0, 1.0, 0.0));

  float diag_tilt = -acos(sqrt(2.0)/sqrt(3.0));
  mat3 rtilt = rotationMatrix(diag_tilt, normalize(vec3(-1.0, 0.0, 1.0)));

  return rtilt * r45;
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

    float direction = time_cycle_int % 2 == 1 ? -1.0 : 1.0;
    vec3 axis = vec3(RT3_INV, -RT3_INV, RT3_INV);

    if (time_cycle_int % 3 == 1)
      axis = vec3(-RT3_INV, RT3_INV, RT3_INV);
    else if (time_cycle_int % 3 == 2)
      axis = vec3(RT3_INV, RT3_INV, -RT3_INV);

    float angle = direction * time * 2.09439510239 / CYCLE_TIME;
    p0 = rotationMatrix(angle, axis) * p0; 
  }

  return sdBox(p0, vec3(CUBE_SIZE)) - ROUNDNESS;
}

float six_cubes(vec3 p0, float cube_time, bool which)
{
  vec3 vec_to_next_cube = vec3(RT2 * CUBE_SIZE, 3.0 * RT2_3 * CUBE_SIZE, 0.0);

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

  // do the left and right
  vec_to_next_cube = vec3(2.0 * RT2 * CUBE_SIZE, 0.0, 0.0);
  float d5 = scene_cube(p0 - vec_to_next_cube, cube_time);
  float d6 = scene_cube(p0 + vec_to_next_cube, cube_time);

  float d = min(d0, d1);
  d = min(d, d2);
  d = min(d, d3);
  d = min(d, d4);
  d = min(d, d5);
  d = min(d, d6);
  return d;
}

float scene(vec3 p0, AlternatingTime at) {
  float d = MAX_DIST;

  if (at.which)
  //if (true)
  {
     d = six_cubes(p0, at.timeA, at.which);
  }
  else
  {
    d = six_cubes(p0, at.timeB, at.which);
  }

  return d;
}

float raymarch(vec3 ro, vec3 rd, AlternatingTime at) {
  float dO = 0.0;
  float d = MAX_DIST;

  for (int i = 0; i < MAX_STEPS; i++) {
    vec3 p = ro + rd * dO;
    d = scene(p, at);
    float dS = d;

    dO += dS;

    if (dO > MAX_DIST || abs(dS) < SURFACE_DIST) {
      d = dO;
      break;
    }
  }
  return d;
}

vec3 getNormal(vec3 p, AlternatingTime at) {
  vec2 e = vec2(.00001, 0);

  vec3 n =
      scene(p, at) - vec3(scene(p - e.xyy, at), scene(p - e.yxy, at), scene(p - e.yyx, at));

  return normalize(n);
}

vec3 lightingForNormal(vec3 normal, AlternatingTime at) {
  vec3 lightDirection1 = normalize(vec3(1.0, 2.0, 0.2));
  float diffuseDot = dot(normal, lightDirection1) * 0.5 + 0.5;
  return diffuseDot * vec3(1.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  const int AA_SAMPLES = 3;
  vec3 color = vec3(0.0);
  float scale = 1.0 + 0.6 * sin(iTime * 0.2 + PI);

  AlternatingTime at = alternating_time(iTime);
  float cube_width = RT2 * 2.0 * CUBE_SIZE;
  float hex_side_3 = 6.0 * RT2_3 * CUBE_SIZE;
  vec3 rd = normalize(vec3(0.0, 0.0, -1.0));

  for (int i = 0; i < AA_SAMPLES; i++) {
    for (int j = 0; j < AA_SAMPLES; j++) {
      // Jittered subpixel sampling
      vec2 offset = vec2(float(i), float(j)) / float(AA_SAMPLES) - 0.5 / float(AA_SAMPLES);
      vec2 uv = 2.0 * ((fragCoord + offset) - 0.5 * iResolution.xy) / iResolution.y;

      uv *= scale;

      // Flip the x and y axes and shift so the top/bottom faces line up
      if (!at.which)
      {
        uv.xy = -uv.xy;
        uv.y += 2.0 * RT2_3 * CUBE_SIZE;
      }

      // Tile the pattern by the cube width horizontally and 3*RT2_3 vertically
      uv.x = mod(uv.x + cube_width * 0.5, cube_width) - cube_width * 0.5;
      uv.y = mod(uv.y + hex_side_3 * 0.5, hex_side_3) - hex_side_3 * 0.5;

      vec3 ro = vec3(uv, 1.0);

      float d = raymarch(ro, rd, at);
      vec3 p = ro + rd * d;

      vec3 sampleColor = vec3(0.01);

      if (d < MAX_DIST) {
        vec3 normal = getNormal(p, at);
        sampleColor = vec3(lightingForNormal(normal, at));
      }

      color += sampleColor;
    }
  }

  color /= float(AA_SAMPLES * AA_SAMPLES);
  fragColor = vec4(color, 1.0);
}