/*
{
  "CATEGORIES" : [
    "Generator", "PATTERN", "Color"
  ],
  "ISFVSN" : "1",
  "INPUTS" : [
    {
      "NAME" : "sphere_scale",
      "TYPE" : "float",
      "DEFAULT" : 0.25
      "MIN" : 0.0,
      "MAX" : 2.0,
    }
  ],
  "CREDIT" : "by CURSORMINER"
}
*/

#define slice_repeat 8.0
#define slice_start 0.56
#define x_speed 1.0
#define z_speed 1.0

// defines
#define MAX_STEPS 500
#define MAX_DIST 1000.0
#define SURFACE_DIST 0.01

float sdSphere(vec3 p, float radius) {
  return length(p) - (radius * sphere_scale * sphere_scale);
}

// subtracting one shape from another
float subtract(float d1, float d2) { return max(-d1, d2); }

float slice(in float coord, in float start, in float finish) {
  return abs(coord - ((start + finish) / 2.0)) - (finish - start) / 2.0;
}

float slicedSphere(vec3 p, in float radius) {
  float d = sdSphere(p, radius);

  float slicer =
      slice(fract(p.y * slice_repeat), slice_start, slice_start + 0.9);

  // subtract the slice from the sphere
  return subtract(slicer, d);
}

float smoothmin(float a, float b, float k) {
  float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
  return mix(b, a, h) - k * h * (1.0 - h);
}

// correct way to repeat space every s units
float repeated_sphere(vec3 p3, float s) {
  vec2 p = p3.xz;
  vec2 id = round(p / s);
  vec2 o = sign(p - s * id); // neighbor offset direction

  float d = 1e20;
  for (int j = 0; j < 2; j++)
    for (int i = 0; i < 2; i++) {
      vec2 rid = id + vec2(i, j) * o;
      vec2 r = p - s * rid;
      float radius = 0.5 + 0.5 * sin(iTime / 2.12341 + float(id));
      d = min(d, slicedSphere(vec3(r.x, p3.y / 6.0, r.y), radius));
    }
  return d;
}

float mirror(float coord, float mirror_position) {
  return -abs(coord) + mirror_position;
}

float scene(vec3 p0) {
  vec3 p = vec3(p0.x, mirror(p0.y, 16.0), p0.z); // mirror the y-coordinate
  float plane1 = p.y;
  float repeat_distance = 7.0;
  float sliced_sphere = repeated_sphere(p, repeat_distance);
  return smoothmin(sliced_sphere, plane1, 0.1);
}

float raymarch(vec3 ro, vec3 rd) {
  float dO = 0.0;
  vec3 color = vec3(0.0);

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
  vec2 e = vec2(.1, 0);

  vec3 n =
      scene(p) - vec3(scene(p - e.xyy), scene(p - e.yxy), scene(p - e.yyx));

  return normalize(n);
}

float softShadows(vec3 ro, vec3 rd, float mint, float maxt, float k) {
  float resultingShadowColor = 1.0;
  float t = mint;
  for (int i = 0; i < 50 && t < maxt; i++) {
    float h = scene(ro + rd * t);
    if (h < 0.001)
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

  // Light Position
  float moving_camera_x = x_speed * (iTime / 2.0) * 7.0;
  float moving_camera_z = z_speed * -moving_camera_x * 7.0;
  vec3 lightPosition =
      vec3(moving_camera_x - 10.0, 6.0, moving_camera_z + 10.0);

  vec3 ro = vec3(moving_camera_x, 3.0, moving_camera_z + 10.0);
  vec3 rd = normalize(vec3(uv, -1.0));

  float d = raymarch(ro, rd);
  vec3 p = ro + rd * d;

  vec3 color = vec3(0.0);

  if (d < MAX_DIST) {
    vec3 normal = getNormal(p);
    vec3 lightDirection = normalize(lightPosition - p);

    float diffuse = max(dot(normal, lightDirection), 0.0);
    float distance_dimming = 12.0 / pow(d, 2.0 / 3.0);
    float shadows = softShadows(p, lightDirection, 0.1, 5.0, 64.0);
    color = vec3(1.0, 1.0, 1.0) * diffuse * distance_dimming * sqrt(shadows);
  }

  fragColor = vec4(color, 1.0);
}
