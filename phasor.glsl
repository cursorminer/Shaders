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
const float ANG_FREQUENCY = 2.0 * PI * FREQUENCY;
const float REPEAT_DISTANCE = TIME_AXIS_SPEED / FREQUENCY;

const int num_samples_per_cycle = int(1.0 / (SAMPLING_PERIOD * FREQUENCY));
const float z_per_sample = REPEAT_DISTANCE / float(num_samples_per_cycle) ;
const float angle_per_sample = -2.0 * PI / float(num_samples_per_cycle);
const float s = sin(angle_per_sample);
const float c = cos(angle_per_sample);
const mat2 rot_per_sample = mat2(c, -s, s, c);

const int NUM_COLORS = 32;
const vec3 PALLETTE[NUM_COLORS] = vec3[NUM_COLORS](
    vec3(0.471, 0.494, 0.149),
    vec3(0.706, 0.737, 0.220),
    vec3(0.808, 0.835, 0.447),
    vec3(0.890, 0.905, 0.686),
    vec3(0.914, 0.925, 0.753),
    vec3(0.937, 0.945, 0.816),
    vec3(0.957, 0.965, 0.878),
    vec3(0.980, 0.980, 0.937),
    vec3(0.929, 0.933, 0.902),
    vec3(0.855, 0.863, 0.800),
    vec3(0.784, 0.796, 0.702),
    vec3(0.635, 0.655, 0.498),
    vec3(0.529, 0.553, 0.376),
    vec3(0.267, 0.278, 0.067),
    vec3(0.533, 0.553, 0.133),
    vec3(0.780, 0.812, 0.220),
    vec3(0.859, 0.878, 0.498),
    vec3(0.937, 0.945, 0.773),
    vec3(0.949, 0.957, 0.820),
    vec3(0.961, 0.969, 0.867),
    vec3(0.976, 0.976, 0.910),
    vec3(0.988, 0.988, 0.957),
    vec3(0.706, 0.922, 0.992),
    vec3(0.416, 0.843, 0.984),
    vec3(0.122, 0.765, 0.976),
    vec3(0.020, 0.588, 0.780),
    vec3(0.012, 0.369, 0.482),
    vec3(0.012, 0.294, 0.388),
    vec3(0.000, 0.545, 0.518),
    vec3(0.000, 0.910, 0.863),
    vec3(0.271, 1.000, 0.965),
    vec3(0.635, 1.000, 0.980) 
);

float softsquare(in float phase, in float smoothness, in float pw)
{
    float s1 = smoothstep(0.0, smoothness, phase);
    float s2 = smoothstep(pw, pw + smoothness, phase);
    return s1 - s2;
}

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
    return MAX_DIST;
}

// The z coordinate for the moving arrows
// it repeats/resets every complete phasor rotation
float moving_z(float z_coord)
{
    float phase = fract(iTime * FREQUENCY);
    z_coord -= REPEAT_DISTANCE * phase;
    return REPEAT_DISTANCE * fract(z_coord / REPEAT_DISTANCE) + z_per_sample * 0.5;
}

float scene(vec3 p, mat2 phasor_rot) {
    float t = iTime;
  
    // Avoid the massive for loop if we're outside the cylinder
    // containing the arrows
    float d_bounding = max(-p.z-1.0, length(p.xy) - AMPLITUDE * 1.6);
    float d_plane = p.y + AMPLITUDE + 0.5;
    if (d_bounding > 0.0)
    {
      return min(d_bounding + 0.4, d_plane);
    }

    vec3 p_phasor = p;
    p_phasor.xy *= phasor_rot;
    float d_phasor = sdArrow(p_phasor);

    vec3 p_sample_arrows = p;
    p_sample_arrows.z = moving_z(p_sample_arrows.z);
    
    float dA = MAX_DIST;
    for (int i = 0; i < num_samples_per_cycle; i++)
    {
      p_sample_arrows.xy *= rot_per_sample;
      p_sample_arrows.z -= z_per_sample;
      dA = min(dA, sdArrow(p_sample_arrows));
    }

    float d_axis = max(-p.z, length(p.xy)) - CYLINDER_RADIUS;
    return min(d_plane , min(max(-p.z, dA), min(d_axis, d_phasor)));
}

float raymarch(vec3 ro, vec3 rd, mat2 phasor_rot) {
  float dO = 0.0;

  for (int i = 0; i < MAX_STEPS; i++) {
    vec3 p = ro + rd * dO;
    float dS = scene(p, phasor_rot);

    dO += dS;

    if (dO > MAX_DIST || abs(dS) < SURFACE_DIST) {
      break;
    }
  }
  return dO;
}

vec3 getNormal(vec3 p, mat2 phasor_rot) {
  vec2 e = vec2(SURFACE_DIST, 0);

  vec3 n =
      scene(p, phasor_rot) - vec3(scene(p - e.xyy, phasor_rot), scene(p - e.yxy, phasor_rot), scene(p - e.yyx, phasor_rot));

  return normalize(n);
}

float softShadows(vec3 ro, vec3 rd, float mint, float maxt, float k, mat2 phasor_rot) {
  float resultingShadowColor = 1.0;
  float t = mint;
  for (int i = 0; i < 60 && t < maxt; i++) {
    float h = scene(ro + rd * t, phasor_rot);
    if (h < SURFACE_DIST)
      return 0.0;
    resultingShadowColor = min(resultingShadowColor, k * h / t);
    t += h;
  }
  return resultingShadowColor;
}

vec3 color_for_position(vec3 p)
{
  if (sd_bounding_volume(p) < 0.01)
  {
    return WHITE;
  }
  if (p.z < z_per_sample * 0.2)
  {
    return vec3(0.3);
  }

  float z = moving_z(p.z);
  int n = int(floor(z / z_per_sample + 0.5)) % NUM_COLORS;
  return PALLETTE[n];
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 uv = gl_FragCoord.xy / iResolution.xy;
  uv -= 0.5;
  uv.x *= iResolution.x / iResolution.y;

  vec3 ro = vec3(-1.0, 0.0, -7.0);
  vec3 rd = normalize(vec3(uv, 1.0));

  float view_move = softsquare(fract(iTime * 0.05), 0.4, 0.45);
  float elevation = -2.0942 * view_move;
  ro.z -= view_move * 25.0;
  ro.y += view_move * 3.0;
  ro = rot(ro, vec3(INVRT3,-INVRT3,INVRT3), elevation);
  rd = rot(rd, vec3(INVRT3,-INVRT3,INVRT3), elevation);
  ro.xz -= view_move * vec2(0.0, -20.0);

  float angle = fract(iTime * FREQUENCY) * 2.0 * PI;
  float sa = sin(angle);
  float ca = cos(angle);
  mat2 phasor_rot = mat2(ca, -sa, sa, ca);

  float d = raymarch(ro, rd, phasor_rot);
  vec3 p = ro + rd * d;
  vec3 sky_color = PALLETTE[7];
  vec3 color = sky_color;

  if (d < MAX_DIST) {
    vec3 normal = getNormal(p, phasor_rot);
    vec3 lightDirection1 = normalize(vec3(4.0, 1.5, 0.0));

    float diffuseDot = dot(normal, lightDirection1) * 0.5 + 0.5;
    float diffuseMax = max(0.0, dot(normal, lightDirection1));
    float diffuseMix = mix(diffuseDot, diffuseMax, 0.2);

    vec3 object_color = color_for_position(p);

    float shadow = softShadows(p, lightDirection1, 0.03, 80.0, 45.0, phasor_rot);
    float fog_amount = 29.0;
    float fog = clamp(exp(length(p) / fog_amount) / exp(100.0 / fog_amount), 0.0, 1.0);

    color = object_color * diffuseMix * (0.4 + 0.5 * shadow);
    color = mix(color, sky_color, fog); 
  }
  color = sqrt(color);
  fragColor = vec4(color, 1.0);
}
