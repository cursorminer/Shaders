#define x_speed 0.262
#define z_speed 0.3362
#define MAX_STEPS 500
#define MAX_DIST 140.0
#define SURFACE_DIST 0.0001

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
    float d = MAX_DIST;
    float posvar = 0.2 * sin(p0.x * 0.1) + 0.2 * sin(p0.y * 0.02);
    float end_plane = p0.z + 10.0;
    for (int i = 0; i < 4; i++)
    {
    posvar *= p0.x * 0.01;
    p0.y = mirror_repeat(p0.y, -0.5, 1.3);
    p0.x = mirror_repeat(p0.x, -0.6 - posvar, 0.9);

    p0 = mirror_plane(p0, vec3(1.0, 0.0, 0.0), 0.0); // mirror around x plane (LR)
    
    // make the radius depend on y
    p0.x += sin(iTime * x_speed) * 0.2;
    p0.z += cos(iTime * z_speed) * 0.1;
    p0.y += sin(iTime * 0.008) * 0.3;
    p0 -= vec3(0.0, 0.2, -5.0);

    mat3 rot = rotationMatrix(iTime / 9.0, normalize(vec3(3.0, 1.0, 0.2)));
    p0 = rot * p0;

     end_plane = p0.z + 1.0;
    }

  return min(d, min(end_plane, sdRoundBox(p0, vec3(0.4, 0.9, 0.6), 0.06)));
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
      vec3(10.0, 6.0, -10.0);
    vec3 lightPosition2 =
      vec3(-10.0, -6.0, 10.0);

  vec3 ro = vec3(0.0, 0.0, -9.0);
  vec3 rd = normalize(vec3(uv, -1.0));

  // rotate the eye vector upwards 45 degrees
    float angle = radians(-75.0);    
    mat3 rotation = rotationMatrix(angle, vec3(1.0, 0.0, 0.0));
    rd = rotation * rd;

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

    color = lightColor1 * (diffuse1 * shadows1);
  }

  fragColor = vec4(color, 1.0);
}
