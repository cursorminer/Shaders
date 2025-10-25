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

#define RED vec3(1.0, 0.0, 0.0)
#define BLUE vec3(0.0, 0.0, 1.0)
#define YELLOW vec3(1.0, 1.0, 0.0)
#define GREEN vec3(0.0, 1.0, 0.0)
#define WHITE vec3(1.0, 1.0, 1.0)

const float SAMPLING_PERIOD = 0.0625; // how often a new arrow (sample) is generated
const float FREQUENCY = 0.5;
const float ANG_FREQUENCY = 2.0 * PI * FREQUENCY; // 0.5Hz
const float repeat_distance = TIME_AXIS_SPEED / FREQUENCY;

const int num_samples_per_cycle = int(1.0 / (SAMPLING_PERIOD * FREQUENCY));
const float z_per_sample = repeat_distance / float(num_samples_per_cycle) ;
const float angle_per_sample = -2.0 * PI / float(num_samples_per_cycle);
const float s = sin(angle_per_sample);
const float c = cos(angle_per_sample);
const mat2 rot_per_sample = mat2(c, -s, s, c);

// Color Palette in GLSL (normalized RGB)
const int NUM_COLORS = 15;
const vec3 PALLETTE[NUM_COLORS] = vec3[NUM_COLORS](
    vec3(0.235, 0.247, 0.075),  // 100: #3c3f13
    vec3(0.471, 0.494, 0.149),  // 200: #787e26
    vec3(0.706, 0.737, 0.220),  // 300: #b4bc38
    vec3(0.808, 0.835, 0.447),  // 400: #ced572
    vec3(0.890, 0.905, 0.686),  // 500: #e3e7af
    vec3(0.914, 0.925, 0.753),  // 600: #e9ecc0
    vec3(0.937, 0.945, 0.816),  // 700: #eff1d0
    vec3(0.957, 0.965, 0.878),  // 800: #f4f6e0
    vec3(0.980, 0.980, 0.937),  // 900: #fafaef
    vec3(0.416, 0.843, 0.984),  // 800: #6ad7fb
    vec3(0.122, 0.765, 0.976),  // 700: #1fc3f9
    vec3(0.635, 1.000, 0.980),  // 900: #a2fffa
    vec3(0.012, 0.294, 0.388),  // 400: #034b63
    vec3(0.000, 0.180, 0.173),  // 500: #002e2c
    vec3(0.890, 0.905, 0.686)   // DEFAULT
);


vec3 get_color(in int i) {
    if (i == 0) {
        return RED;
    } else if (i == 1) {
        return BLUE;
    } else if (i == 2) {
        return GREEN;
    } else if (i == 3) {
        return YELLOW;
    } else {
        return WHITE;
    }

}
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

float sdArrow(vec3 p)
{
  float dA = sdCylinder(p, CYLINDER_RADIUS, AMPLITUDE);
  p.y -= AMPLITUDE;
  float dC = sdCone(p, CYLINDER_RADIUS * 1.8, AMPLITUDE * 0.3);
  return min(dA, dC) * 0.7 - ROUNDNESS;
}

// Returns the distance to the bounding volume of the cylinder 
// surrounding the arrows and the plane of the ground
float sd_bounding_volume(vec3 p)
{
    float d_front = -p.z;
    float d_bounding = max(d_front, length(p.xy)) - AMPLITUDE * 1.6;
    float d_plane = p.y + AMPLITUDE + 0.5;
    bool outside_cylinder = d_bounding > 0.0;
    bool on_or_below_plane = d_plane < 0.01;
    if (outside_cylinder || on_or_below_plane)
    {
      return min(d_bounding + 0.4, d_plane);
    }
}

// the z coordinate for the moving arrows
// it repeats every complete phasor rotation
float moving_z(float z_coord)
{
    float phase = fract(iTime * FREQUENCY);
    z_coord -= repeat_distance * phase;
    return repeat_distance * fract(z_coord / repeat_distance) + z_per_sample * 0.4;
}

float scene(vec3 p0) {
    float t = iTime;
    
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
    p_moving.z = moving_z(p_moving.z);
    
    // now we draw a complete cycle of arrows
    // TODO we could actually store all the rotations
    // in an array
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

vec3 color_for_position(vec3 p)
{
  if (sd_bounding_volume(p) < 0.01 || p.z < z_per_sample * 0.5)
  {
    return WHITE;
  }
  float z = moving_z(p.z);
  int n = int(floor(z / z_per_sample + 0.4)) % NUM_COLORS;
  return PALLETTE[n];
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 uv = gl_FragCoord.xy / iResolution.xy;
  uv -= 0.5;
  uv.x *= iResolution.x / iResolution.y;

  vec3 ro = vec3(-1.0, 0.0, -7.0);
  vec3 rd = normalize(vec3(uv, 1.0)); // +z is into screen 

  float view_move = softsquare(fract(iTime * 0.05), 0.4, 0.5);
  float elevation = -2.0942 * view_move;
  ro.z -= view_move * 25.0;
  ro = rot(ro, vec3(INVRT3,-INVRT3,INVRT3), elevation);
  rd = rot(rd, vec3(INVRT3,-INVRT3,INVRT3), elevation);
  ro.xz -= view_move * vec2(0.0, -20.0);

  float d = raymarch(ro, rd);
  vec3 p = ro + rd * d;

  vec3 color = vec3(0.3);

  if (d < MAX_DIST) {
    vec3 normal = getNormal(p);
    vec3 lightDirection1 = normalize(vec3(4.0, 1.5, 0.0));

    float diffuseDot = dot(normal, lightDirection1) * 0.5 + 0.5;
    float diffuseMax = max(0.0, dot(normal, lightDirection1));
    float diffuseMix = mix(diffuseDot, diffuseMax, 0.2);

    vec3 object_color = color_for_position(p);

    float shadow = softShadows(p, lightDirection1, 0.03, 80.0, 45.0);

    color = object_color * diffuseMix * (0.4 + 0.5 * shadow);
  }
  color = sqrt(color);
  fragColor = vec4(color, 1.0);
}
