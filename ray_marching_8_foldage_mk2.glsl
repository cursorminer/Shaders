#define x_speed 0.0262
#define y_speed 0.3362
#define MAX_STEPS 100
#define MAX_DIST 250.0
#define SURFACE_DIST 0.01
#define PI 3.14159265358979323846
#define HALF_SQRT2 0.7071067811865476

#define param_scale_factor 1.18
#define param_smoothness 0.02

#define NUM_COLS 8

const vec3 box_size = vec3(0.345, 0.1, 0.4);

const vec3 colors[NUM_COLS] = vec3[NUM_COLS](vec3(0.4), vec3(0.0, 1.0, 1.0), vec3(0.6, 0.6, 0.6), vec3(1.0, 0.97, 0.9), vec3(0.44, 0.5, 0.7), vec3(0.0, 1.0, 1.0), vec3(4.0, 0.97, 0.9), vec3(0.45, 0.35, 0.02));

// cubic polynomial smooth min courtesy of IQ
float smin( float a, float b, float k )
{
    k *= 6.0;
    float h = max( k-abs(a-b), 0.0 )/k;
    return min(a,b) - h*h*h*k*(1.0/6.0);
}

float sdRoundBox( vec3 p, vec3 b, float r )
{
  vec3 q = abs(p) - b + r;
  return length(max(q,0.0)) + min(max(q.x,max(q.y,q.z)),0.0) - r;
}

vec3 mirror_plane(vec3 p, vec3 normal, float d) {
  float dist = dot(p, normal) + d;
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

// rotate around the Y axis
vec3 rotate_y(vec3 p, float angle)
{
  float c = cos(angle);
  float s = sin(angle);
  return vec3(p.x * c + p.z * s, p.y, -p.x * s + p.z * c);
}


float almostIdentity( float x, float n )
{
    return sqrt(x*x+n*n);
}

float mirror_repeat_soft(float x, float m1, float m2) 
{
  float ph = fract((x - m1) / (2.0 * (m2 - m1)));
  float tri = min(ph, 1.0 - ph);
  float soft_tri = 1.0 - almostIdentity(1.0 - tri, 0.3);
  return soft_tri * 2.0 * (m2 - m1);
}


// repeating mirror function:
// with 2 mirrors at m1 and m2
float mirror_repeat(float x, float m1, float m2) 
{
  float ph = fract((x - m1) / (2.0 * (m2 - m1)));
  return min(ph, 1.0 - ph) * 2.0 * (m2 - m1);
}

float hash(vec2 p) {
  return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float scene(vec3 p0, out int oid, in vec3 movement) {
  // infinite mirror in all directions
  p0.y = mirror_repeat_soft(p0.y, -1.75, 1.75);
  p0.x = mirror_repeat_soft(p0.x, -1.75, 1.75);
  p0.z = mirror_repeat_soft(p0.z, -1.75, 10.0);

  vec3 box_pos = vec3(0.0, 0.0, 0.0);
  vec3 box_size = vec3(box_size.x - movement.y * 0.07, box_size.y + movement.y * 0.3, box_size.z - movement.y * 0.09);

  p0 -= box_pos;

  // The center box
  float d = sdRoundBox(p0, box_size, param_smoothness);
  vec3 p1 = p0;

  float scale = 1.0;
  float radius = param_smoothness;
  float smoothing = param_smoothness;

  // mirror the scene around the x = y plane
  p1.xy = p1.y > p1.x ? p1.yx : p1.xy;
  // similarly for the x = z plane
  p1.xz = p1.z > p1.x ? p1.zx : p1.xz;
  // and the z = y plane

  const int NUM_ITERS = 12;

  for (int i = 0; i < NUM_ITERS; i++) {
    scale *= param_scale_factor;
    p1 = p1 * param_scale_factor;
    p1.x -= movement.x * box_size.x;
    radius *= param_scale_factor;
    smoothing = smoothing / param_scale_factor;
    // rotate around the Y axis
    vec3 p2 = rotate_y(p1, movement.y);
    float rep_d = sdRoundBox(p2, box_size, radius) / scale;
    oid = rep_d < d ? i  + 1 : oid;
    d = smin(d, rep_d, smoothing);
  }
  return d;
}

float raymarch(vec3 ro, vec3 rd, out int oid, in vec3 movement) {
  float dO = 0.0;

  for (int i = 0; i < MAX_STEPS; i++) {
    vec3 p = ro + rd * dO;
    float dS = scene(p, oid, movement);

    dO += dS;

    if (dO > MAX_DIST || abs(dS) < SURFACE_DIST) {
      break;
    }
  }
  return dO;
}

vec3 getNormal(vec3 p, in vec3 movement) {
  vec2 e = vec2(.001, 0);
  int oid = 0;
  vec3 n = scene(p, oid, movement) - vec3(scene(p - e.xyy, oid, movement), scene(p - e.yxy, oid, movement), scene(p - e.yyx, oid, movement));
  return normalize(n);
}

float softShadows(vec3 ro, vec3 rd, float mint, float maxt, float k, in vec3 movement) {
  float resultingShadowColor = 1.0;
  float t = mint;
  int oid = 0;
  for (int i = 0; i < 50 && t < maxt; i++) {
    float h = scene(ro + rd * t, oid, movement);
    if (h < 0.001)
      return 0.0;
    resultingShadowColor = min(resultingShadowColor, k * h / t);
    t += h;
  }
  return resultingShadowColor;
}

float end_wangler(float x)
{
  return min(exp(-25.0 * (0.98 - x)), 1.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 uv = gl_FragCoord.xy / iResolution.xy;
  uv -= 0.5;
  uv.x *= iResolution.x / iResolution.y;

  vec3 lightPosition1 = vec3(10.0, 6.0, 10.0);
  vec3 lightPosition2 = vec3(-10.0, -6.0, -10.0);

  // rotate the whole scene according to the mouse position
  // such that we always look at the center of the scene
  vec3 ro = vec3(0.0, 0.0, 9.0);
  float angle_x = -(2.0 * iMouse.x / iResolution.x - 1.0) * 6.28318530718; // 2 * PI
  float angle_y = -(2.0 * iMouse.y / iResolution.y - 1.0) * 6.28318530718; // 2 * PI

  // slowly revolve the x
  angle_x += x_speed * iTime;
  angle_y += y_speed * iTime / 6.0;

  mat3 rotation = rotationMatrix(angle_x, vec3(0.0, 1.0, 0.0)) *
                  rotationMatrix(angle_y, vec3(1.0, 0.0, 0.0));
  ro = rotation * (ro - vec3(0.0, 0.0, -1.0)) + vec3(0.0, 0.0, -1.0);

  vec3 rd = normalize(vec3(uv, -1.0));
  rd = rotation * rd;
  lightPosition1 = rotation * lightPosition1;

  

  int oid = 0;
  vec3 movement;
  movement.x =  (0.5 * sin(iTime / 2.0) + 0.5);
  movement.y = PI * end_wangler(movement.x);
  movement.x *= 6.0;
  float d = raymarch(ro, rd, oid, movement);
  vec3 p = ro + rd * d;

  
  vec3 color = vec3(0.0);

  if (d < MAX_DIST) {
    vec3 normal = getNormal(p, movement);
    vec3 lightDirection1 = normalize(lightPosition1 - p);

    float diffuse1 = max(dot(normal, lightDirection1), 0.0) + 0.05;
    float shadows1 = softShadows(p, lightDirection1, 0.1, 5.0, 8.0, movement);

    vec3 lightColor1 = colors[oid % NUM_COLS];

    color = lightColor1 * (diffuse1 * 0.5 * (0.5 + shadows1));

  // make this exponential
    float fogFactor = clamp(d / (0.9 * MAX_DIST), 0.0, 1.0);
    color = mix(color, vec3(0.0, 0.0, 0.1), fogFactor);
  }

  fragColor = vec4(color, 1.0);
}
