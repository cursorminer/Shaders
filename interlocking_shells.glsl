// PARAMS
#define sphere_scale 1.5
#define slice_repeat 8.0
#define slice_start 0.56
#define x_speed 1.0
#define z_speed 1.0

// defines
#define MAX_STEPS 500
#define MAX_DIST 1000.0
#define SURFACE_DIST 0.001

struct Thing {
  vec3 position;
  float radius;
};

float sdSphere(vec3 p, float radius) {
  return length(p) - radius;
}

// subtracting one shape from another
float subtract(float d1, float d2) { return max(-d2, d1); }

float smoothSubtract(float d1, float d2, float k) {
    return max(-k, max(d1, -d2));
}
float slice(in float coord, in float start, in float finish) {
  return abs(coord - ((start + finish) / 2.0)) - (finish - start) / 2.0;
}

float smoothmin(float a, float b, float k) {
  float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
  return mix(b, a, h) - k * h * (1.0 - h);
}

// correct way to repeat space every s units
// wouldn't it be cool to pass functions in here...? no can do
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
      d = min(d, sdSphere(vec3(r.x, p3.y, r.y), radius));
    }
  return d;
}

float mirror(float coord, float mirror_position) {
  return -abs(coord) + mirror_position;
}

float torus(vec3 p, vec2 t) {
  vec2 q = vec2(length(p.xz) - t.x, p.y);
  return length(q) - t.y;
}

vec3 rotate(vec3 p, float angle, vec3 axis) {
  float c = cos(angle);
  float s = sin(angle);
  vec3 r = p * c + cross(axis, p) * s + axis * dot(axis, p) * (1.0 - c);
  return r;
}

float rotating_ring(vec3 uv, vec3 position, vec3 t, float rotation_speed, bool axis)
{
  float pi_2 = 3.1415926535897932384626433832795 * 0.5;
    // t.x is the radius of the ring
    // t.y is the thickness of the ring
    // t.z is the height of the ring
    vec3 p = uv - position;
    float d1 = sdSphere(p, t.x);
    float d2 = sdSphere(p, t.x - t.y); 
    // rotate the coordinates around the x axis
    float angle = iTime * rotation_speed;
    float sqrt2 = sqrt(2.0);
    vec3 v_axis = axis ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
    vec3 p_tip = rotate(p, 1.0, vec3(1.0, 0.0, 0.0) );
    vec3 prot = rotate(p_tip, angle, v_axis);

    float d_slice1 = -(prot.y - t.x * t.z);
    float d_slice2 = (prot.y + t.x * t.z);

    float smoothness = 0.01;

    return smoothSubtract(smoothSubtract(smoothSubtract(d1, d2, smoothness), d_slice1,smoothness), d_slice2, smoothness);
}

float rotating_torus(vec3 uv, vec3 position, vec2 t, float rotation_speed ) {
    vec3 p = uv - position;

    
    // rotate the coordinates around the x axis
    float angle = iTime * rotation_speed;
    vec3 prot = vec3(
        p.x,
        p.y * cos(angle) - p.z * sin(angle),
        p.y * sin(angle) + p.z * cos(angle)
    );

    return torus(prot, t);
}

// soft minimum function to create smooth transitions
float softmin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

// !!!!!!!!!!!!!
// Subtract one sphere from another to get a shell/ bowl
// !!!!!!!!!!!!!
float scene(vec3 uv) {
    vec3 ring_position = vec3(0.0, 0.0, -5.0);

    vec3 ring_size = vec3(6.0, 0.25, 0.25);

    const int num_tori = 8;

    float speed = 0.7;
    
    bool axis = true; 
    float tori = rotating_ring(uv, ring_position, ring_size, speed, axis);    
    vec3 shrink_factor = vec3(0.75, 0.90, 0.95);
    float speed_factor = 1.2;
    for (int i = 0; i < num_tori; i++) {
        speed = speed * speed_factor;
        ring_size *= shrink_factor;
        bool axis = i % 2 == 0;
        tori = min(tori, rotating_ring(uv, ring_position, ring_size, speed, axis));
    }

    float d_floor = uv.y + 2.0;

    return softmin(tori, d_floor, 0.3);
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

  vec3 lightPosition1 =
      vec3(-18.0, 26.0, 20.0);
    vec3 lightPosition2 =
      vec3(10.0, -1.0, 20.0);

  vec3 ro = vec3(0.0, 0.0, 10.0);
  vec3 rd = normalize(vec3(uv, -1.0));

  float d = raymarch(ro, rd);
  vec3 p = ro + rd * d;

  vec3 color = vec3(0.0);

  if (d < MAX_DIST) {
    vec3 normal = getNormal(p);
    vec3 lightDirection1 = normalize(lightPosition1 - p);
    vec3 lightDirection2 = normalize(lightPosition2 - p);

    float diffuse1 = max(dot(normal, lightDirection1), 0.0);
    float diffuse2 = 0.3 * max(dot(normal, lightDirection2), 0.0);
    vec3 diffuse_color1 = vec3(diffuse1, diffuse1, 0.0);
    vec3 diffuse_color2 = vec3(diffuse2, 0.0, diffuse2);

    float distance_dimming = 1.0; // 6.0 / pow(d, 2.0 / 3.0);
    float shadows1 = softShadows(p, lightDirection1, 0.1, 5.0, 14.0);
    float shadows2 = softShadows(p, lightDirection2, 0.1, 5.0, 64.0);
    float shadows = max(shadows1, shadows2);
    color = vec3(1.0, 1.0, 1.0) * diffuse1 * distance_dimming * sqrt(shadows1) + 0.01;
  }

  fragColor = vec4(color, 1.0);
}
