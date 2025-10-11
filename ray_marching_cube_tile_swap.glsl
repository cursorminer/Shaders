#define x_speed 0.262
#define z_speed 0.3362
#define MAX_STEPS 500
#define MAX_DIST 140.0
#define SURFACE_DIST 0.0001
#define PI 3.14159265359
#define STOP_TIME 2.0

// calculate the positions of the corners of the cube, and work out what the quads are for the faces
// as seen from the camera in uv space

// The calculate the colors of each quad, use the lighting function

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

    return AlternatingTime(timeA, timeB, flip);
}

float scene(vec3 p0) {
  float d = MAX_DIST;
  AlternatingTime at = alternating_time(iTime);
  float cube_time = at.timeA;
  float rhom_time = at.timeB;

  if (!at.which)
  {
    // rotate so 1,1,1 corner is at top pointing away from us
    // i.e. the vector -1,1,-1 points toward us
    // this needs 45 dgree aroundx axis and 45 around y axis
    float angle_45 = PI / 4.0;
    p0 = rotationMatrix(-angle_45, normalize(vec3(1.0, 0.0, 0.0))) * p0;
    p0 = rotationMatrix(-angle_45, normalize(vec3(0.0, 1.0, 0.0))) * p0;

    // rotate around 1,1,1 corner over time
    float angle = cube_time * PI * STOP_TIME / 6.0;
    
    p0 = rotationMatrix(angle, normalize(vec3(1.0, 1.0, 1.0))) * p0;
    
    d = sdBox(p0, vec3(0.25)) - 0.002;
  }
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
  vec2 e = vec2(.001, 0);

  vec3 n =
      scene(p) - vec3(scene(p - e.xyy), scene(p - e.yxy), scene(p - e.yyx));

  return normalize(n);
}

vec3 colorForNormal(vec3 normal) {
  vec3 lightDirection1 = normalize(vec3(1.0, 1.8, 0.5));

  float diffuseDot = dot(normal, lightDirection1) * 0.5 + 0.5;
  float diffuseMax = max(0.0, dot(normal, lightDirection1));
  float diffuseMix = mix(diffuseDot, diffuseMax, 0.8);

  // assume white light
  return diffuseMix * vec3(1.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 uv = gl_FragCoord.xy / iResolution.xy;
  uv -= 0.5;
  uv.x *= iResolution.x / iResolution.y;

  // we are loooking toward the origin, in negative z direction
  vec3 ro = vec3(uv, 1.0);
  vec3 rd = normalize(vec3(0.0, 0.0, -1.0));

  float d = raymarch(ro, rd);
  vec3 p = ro + rd * d;

  vec3 color = vec3(0.01);

  if (d < MAX_DIST) {
    vec3 normal = getNormal(p);
    color = colorForNormal(normal);
  }
  color = sqrt(color);
  fragColor = vec4(color, 1.0);
}