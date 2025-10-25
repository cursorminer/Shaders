#define MAX_STEPS 400
#define MAX_DIST 200.0
#define SURFACE_DIST 0.001
#define AMPLITUDE 2.5
#define PI 3.151926535
#define INVRT2 0.7071067811865475
#define INVRT3 0.5773502691896258
#define rot(P,A,a) ( mix( A*dot(P,A), P, cos(a) ) + sin(a)*cross(P,A))

#define x_speed 0.3
#define TIME_AXIS_SPEED 8.0 // how far the z axis moves per second
#define CYLINDER_RADIUS 0.06
#define ROUNDNESS 0.004

const float SAMPLING_PERIOD = 0.125; // how often a new arrow (sample) is generated
const float FREQUENCY = 0.25;
const float ANG_FREQUENCY = 2.0 * PI * FREQUENCY; // 0.5Hz
const float repeat_distance = TIME_AXIS_SPEED / FREQUENCY;

const int num_samples_per_cycle = int(1.0 / (SAMPLING_PERIOD * FREQUENCY));
const float z_per_sample = repeat_distance / float(num_samples_per_cycle) ;
const float angle_per_sample = -2.0 * PI / float(num_samples_per_cycle);
const float s = sin(angle_per_sample);
const float c = cos(angle_per_sample);
const  mat2 rot_per_sample = mat2(c, -s, s, c);

float softsquare(in float phase, in float smoothness, in float pw)
{
    float s1 = smoothstep(0.0, smoothness, phase);
    float s2 = smoothstep(pw, pw + smoothness, phase);
    return s1 - s2;
}

// rounded cylinder capsule pointing up
float sdCylinder( vec3 p, float r, float h )
{
  vec3 pmid = vec3(0.0, min(h, abs(p.y)), 0.0);
  return length(p - pmid) - r;
}

float sdCone(vec3 p, float r, float h)
{
  float ymid = min(h, abs(p.y));
  float r_taper = r - r * ymid / h;
  vec3 pmid = vec3(0.0, ymid, 0.0);
  return length(p - pmid) - r_taper;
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

// repeating mirror function:
// with 2 mirrors at m1 and m2
float mirror_repeat(float x, float m1, float m2) 
{
  float ph = fract((x - m1) / (2.0 * (m2 - m1)));
  return min(ph, 1.0 - ph) * 2.0 * (m2 - m1);
}

// draw an arrow from p1 to p2
float sdArrow(vec3 p)
{
  float dA = sdCylinder(p, CYLINDER_RADIUS, AMPLITUDE);
  p.y -= AMPLITUDE;
  float dC = sdCone(p, CYLINDER_RADIUS * 1.8, AMPLITUDE * 0.3);
  return min(dA, dC) * 0.7 - ROUNDNESS;
}

float scene(vec3 p0) {
    float t = iTime;
    
    // rotate the scene
    float d_front = -p0.z;
    float d_bounding = max(d_front, length(p0.xy)) - AMPLITUDE * 1.6;
    float d_plane = p0.y + AMPLITUDE + 0.5;
    if (d_bounding > 0.0)
    {
      return min(d_bounding + 0.4, d_plane);
    }

    float d_time = max(d_front, length(p0.xy)) - CYLINDER_RADIUS;

    // the time axis

    // TODO extract this to top of main
    float phase = fract(t * FREQUENCY);

    // TODO extract this to top of main
    float angle = phase * 2.0 * PI;
    float sa = sin(angle);
    float ca = cos(angle);
    vec3 pPhasor = p0;
    pPhasor.xy *= mat2(ca, -sa, sa, ca);
    float d_phasor = sdArrow(pPhasor);

    vec3 p_moving = p0;
    p_moving.z -= repeat_distance * phase;
    p_moving.z = repeat_distance * fract(p_moving.z / repeat_distance) + z_per_sample * 0.1;

    // now we draw a complete cycle of arrows
    float dA = MAX_DIST;
    vec3 pArrow = p_moving;
    for (int i = 0; i < num_samples_per_cycle; i++)
    {
      pArrow.xy *= rot_per_sample;
      pArrow.z -= z_per_sample;
      dA = min(dA, sdArrow(pArrow));
    }

    dA = max(-p0.z, dA);

    return min(d_plane , min(dA, min(d_time, d_phasor)));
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
  vec2 e = vec2(SURFACE_DIST, 0);

  vec3 n =
      scene(p) - vec3(scene(p - e.xyy), scene(p - e.yxy), scene(p - e.yyx));

  return normalize(n);
}

float softShadows(vec3 ro, vec3 rd, float mint, float maxt, float k) {
  float resultingShadowColor = 1.0;
  float t = mint;
  for (int i = 0; i < 60 && t < maxt; i++) {
    float h = scene(ro + rd * t);
    if (h < SURFACE_DIST)
      return 0.0;
    resultingShadowColor = min(resultingShadowColor, k * h / t);
    t += h;
  }
  return resultingShadowColor;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 uv = gl_FragCoord.xy / iResolution.xy;
  uv -= 0.5;
  uv.x *= iResolution.x / iResolution.y;

  vec3 ro = vec3(0.0, 0.0, -7.0);
  vec3 rd = normalize(vec3(uv, 1.0)); // +z is into screen 

  float view_move = softsquare(fract(iTime * 0.05), 0.4, 0.5);
  float elevation = -2.05 * view_move;
  ro.z -= view_move * 25.0;
  ro = rot(ro, vec3(INVRT3,-INVRT3,INVRT3), elevation);
  rd = rot(rd, vec3(INVRT3,-INVRT3,INVRT3), elevation);
  ro.xz -= view_move * vec2(0.0, -13.0);

  float d = raymarch(ro, rd);
  vec3 p = ro + rd * d;

  vec3 color = vec3(0.3);

  if (d < MAX_DIST) {
    vec3 normal = getNormal(p);
    vec3 lightDirection1 = normalize(vec3(4.0, 1.5, 0.0));

    float diffuseDot = dot(normal, lightDirection1) * 0.5 + 0.5;
    float diffuseMax = max(0.0, dot(normal, lightDirection1));
    float diffuseMix = mix(diffuseDot, diffuseMax, 0.2);

    vec3 lightColor1 = vec3(1.0, 1.0, 1.0);

    float shadow = softShadows(p, lightDirection1, 0.03, 80.0, 45.0);

    color = lightColor1 * diffuseMix * (0.5 + 0.5 * shadow);
  }
  color = sqrt(color);
  fragColor = vec4(color, 1.0);
}
