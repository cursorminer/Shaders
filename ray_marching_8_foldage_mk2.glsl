#define x_speed 0.0262
#define z_speed 0.3362
#define MAX_STEPS 100
#define MAX_DIST 200.0
#define SURFACE_DIST 0.01
#define PI 3.14159265358979323846

#define param_scale_factor 1.23
#define param_smoothness 0.05
#define param_twist_amount 0.25

// Precomputed 90-degree rotation matrices
const mat3 rot_x_90 = mat3(
    1.0, 0.0, 0.0,
    0.0, 0.0, -1.0,
    0.0, 1.0, 0.0
);

const mat3 rot_y_90 = mat3(
    0.0, 0.0, -1.0,
    0.0, -1.0, 0.0,
    1.0, 0.0, 0.0
);

const mat3 rot_z_90 = mat3(
    0.0, -1.0, 0.0,
    1.0, 0.0, 0.0,
    0.0, 0.0, 1.0
);

// Array of rotation matrices (if your GLSL version supports it)
const mat3 rots[3] = mat3[3](rot_x_90, rot_y_90, rot_z_90);

// cubic polynomial
float smin( float a, float b, float k )
{
    k *= 6.0;
    float h = max( k-abs(a-b), 0.0 )/k;
    return min(a,b) - h*h*h*k*(1.0/6.0);
}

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

float scene(vec3 p0) {
  float distance = length(p0);
  float thingy = 0.5 * sin(iTime / 2.0) + 0.5;

  // infinite mirror in y direction
  p0.y = mirror_repeat(p0.y, -1.75, 1.75);
  p0.x = mirror_repeat(p0.x, -1.75, 1.75);
  p0.z = mirror_repeat(p0.z, -1.75, 1.75);

  vec3 box_pos = vec3(0.0, 0.0, 0.0);
  vec3 box_size = vec3(0.345, 0.1, 0.4);

  p0 -= box_pos;
  float displace = 6.0 * thingy;
  float d = sdRoundBox(p0, box_size, 0.06);
  vec3 p1 = p0;
  for (int i = 0; i < 3; i++) {
      mat3 rotation = rots[i]; //90 degrees
      p1 = rotation * p0;

      float scale = 1.0;
      float radius = param_smoothness;
      float smoothing = param_smoothness;

      for (int i = 0; i < 12; i++) {
          scale *= param_scale_factor;

          
          p1 = p1 * param_scale_factor;
          p1.x -= displace * box_size.x;
          radius *= param_scale_factor;
          smoothing = smoothing / param_scale_factor;
          float rep_d = sdRoundBox(p1, box_size, radius) / scale;
          d = smin(d, rep_d, smoothing);
      }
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
      vec3(10.0, 6.0, 10.0);
    vec3 lightPosition2 =
      vec3(-10.0, -6.0, -10.0);

  // rotate the whole scene according to the mouse position
  // such that we always look at the center of the scene
  vec3 ro = vec3(0.0, 0.0, 9.0);
    float angle_x = -(2.0 * iMouse.x / iResolution.x - 1.0) * 6.28318530718; // 2 * PI
    float angle_y = -(2.0 * iMouse.y / iResolution.y - 1.0) * 6.28318530718; // 2 * PI

    // slowly revolve the x
    angle_x += x_speed * iTime;

    mat3 rotation = rotationMatrix(angle_x, vec3(0.0, 1.0, 0.0)) *
                    rotationMatrix(angle_y, vec3(1.0, 0.0, 0.0));
    ro = rotation * (ro - vec3(0.0, 0.0, -1.0)) + vec3(0.0, 0.0, -1.0);

  vec3 rd = normalize(vec3(uv, -1.0));
  // rotate the ray direction
  rd = rotation * rd;
  // rotate the light positions
  lightPosition1 = rotation * lightPosition1;
  lightPosition2 = rotation * lightPosition2;


  float d = raymarch(ro, rd);
  vec3 p = ro + rd * d;

  vec3 color = vec3(0.0);

  if (d < MAX_DIST) {
    vec3 normal = getNormal(p);
    vec3 lightDirection1 = normalize(lightPosition1 - p);
    vec3 lightDirection2 = normalize(lightPosition2 - p);

    float diffuse1 = max(dot(normal, lightDirection1), 0.0) + 0.05;
    float diffuse2 = max(dot(normal, lightDirection2), 0.0) + 0.05;
    float shadows1 = softShadows(p, lightDirection1, 0.1, 5.0, 8.0);
    float shadows2 = softShadows(p, lightDirection2, 0.1, 5.0, 8.0);

    vec3 lightColor1 = vec3(0.0, 1.0, 1.0);
    vec3 lightColor2 = vec3(0.2, 0.0, 0.0);

    color = lightColor1 * (diffuse1 * 0.5 * (0.5 + shadows1));

    // apply distance fog
    float fogFactor = clamp(d / (0.9 * MAX_DIST), 0.0, 1.0);
    color = mix(color, vec3(0.0, 0.0, 0.1), fogFactor);
  }

  fragColor = vec4(color, 1.0);
}
