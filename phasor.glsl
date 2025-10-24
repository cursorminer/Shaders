#define MAX_STEPS 200
#define MAX_DIST 240.0
#define SURFACE_DIST 0.01
#define AMPLITUDE 2.5
#define PI 3.151926535

#define x_speed 0.3
#define z_speed 0.0
#define TIME_AXIS_SPEED 8.0 // how far the z axis moves per second
#define CYLINDER_RADIUS 0.07
const float SAMPLING_PERIOD = 0.125; // how often a new arrow (sample) is generated
const float FREQUENCY = 0.25; // 0.5Hz
const float ANGULAR_FREQUENCY = 2.0 * PI * FREQUENCY;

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

// rounded cylinder capsule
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

// draw an arrow from p1 to p2
float sdArrow(vec3 p)
{
  float dA = sdCylinder(p, CYLINDER_RADIUS, AMPLITUDE);
  //p.y -= AMPLITUDE;
  //float dC = sdCone(p, CYLINDER_RADIUS * 1.8, AMPLITUDE * 0.3);
  //return min(dA, dC);
  return dA;
}

struct Complex
{
  float im;
  float re;
};

// complex multiplication
Complex cmult(Complex a, Complex b)
{
  return Complex(a.re * b.re - a.im * b.im, a.re * b.im + a.im * b.re); 
}

float scene(vec3 p0) {
    // rotate the scene
    p0 *= rotationMatrix(0.5 * sin(iTime * x_speed), vec3(0.0, 1.0, 0.0));
    p0 *= rotationMatrix(iTime * z_speed, vec3(0.0, 0.0, 1.0));

    // the time axis
    float d_time = max(-p0.z, length(p0.xy)) - CYLINDER_RADIUS;

    float angle = iTime * ANGULAR_FREQUENCY - PI * 0.7;
    float s = sin(angle);
    float c = cos(angle);
    vec3 pPhasor = p0;
    pPhasor.xy *= mat2(c, -s, s, c);
    float d_phasor = sdArrow(pPhasor);
    // the projection on the x
    //d_phasor = min(d_phasor, sdArrow(p0, vec3(0.0), vec3(cos(angle) * AMPLITUDE, 0.0, 0.0)));

    // arrows

    // z axis moves forward by iTime
    vec3 p_moving = p0;

    // sampling z is the distance in z coord per sample
    float dArrows = MAX_DIST;

    // repeating coordinates every wave length 
    // i.e. TIME_AXIS_SPEED / FREQUENCY
    float repeat_distance = TIME_AXIS_SPEED / FREQUENCY;
    p_moving.z -= repeat_distance * fract(iTime * FREQUENCY);
    p_moving.z = repeat_distance * fract(p_moving.z / repeat_distance);

    // now we draw a complete cycle of arrows

    // precompute a complex 
    Complex phasor = Complex(1.0, 0.0);
    Complex phase_mult = Complex(cos(ANGULAR_FREQUENCY), sin(ANGULAR_FREQUENCY));
    int num_samples_per_cycle = int(1.0 / (SAMPLING_PERIOD * FREQUENCY));
    float dA = MAX_DIST;
    for (int i = 0; i < num_samples_per_cycle + 1; i++)
    {
      float angle_bar = -2.0 * PI * float(i) / float(num_samples_per_cycle);
      float z = repeat_distance * float(i) / float(num_samples_per_cycle) ;

      Complex complex_xy = Complex(p_moving.x, p_moving.y);
      Complex rot = cmult(phasor, complex_xy);
      dA = min(dA, sdArrow( vec3(rot.re, rot.im, p_moving.z)));

      phasor = cmult(phasor, phase_mult);
    }

    dArrows = max(-p0.z, dA);

    float d_plane = p0.y + AMPLITUDE + 0.5;
    return min(d_plane , min(dArrows, min(d_time, d_phasor)));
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
  vec2 e = vec2(.00001, 0);

  vec3 n =
      scene(p) - vec3(scene(p - e.xyy), scene(p - e.yxy), scene(p - e.yyx));

  return normalize(n);
}

float softShadows(vec3 ro, vec3 rd, float mint, float maxt, float k) {
  float resultingShadowColor = 1.0;
  float t = mint;
  for (int i = 0; i < 100 && t < maxt; i++) {
    float h = scene(ro + rd * t);
    if (h < 0.0001)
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

  vec3 ro = vec3(0.2, 3.0, -10.0);
  vec3 rd = normalize(vec3(uv, 1.0)); // +z is into screen 
  // rotate down slightly
  rd *= rotationMatrix(0.3, vec3(1.0, 0.0, 0.0));

  float d = raymarch(ro, rd);
  vec3 p = ro + rd * d;

  vec3 color = vec3(0.01);

  if (d < MAX_DIST) {
    vec3 normal = getNormal(p);
    vec3 lightDirection1 = normalize(vec3(2.0, 1.8, 0.0));

    float diffuseDot = dot(normal, lightDirection1) * 0.5 + 0.5;
    float diffuseMax = max(0.0, dot(normal, lightDirection1));
    float diffuseMix = mix(diffuseDot, diffuseMax, 0.2);

    vec3 lightColor1 = vec3(1.0, 1.0, 1.0);

    // TODO only do the shadows if we are not 
    float shadow = softShadows(p, lightDirection1, 0.03, 80.0, 18.0);

    color = lightColor1 * diffuseMix * (0.5 + 0.5 * shadow);
  }
  color = sqrt(color);
  fragColor = vec4(color, 1.0);
}
