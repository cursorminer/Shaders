#define x_speed 0.262
#define z_speed 0.3362
#define MAX_STEPS 500
#define MAX_DIST 150.0
#define SURFACE_DIST 0.0001
#define PI 3.14159265358979323846
#define light_narrowness 0.2
#define reflectivity 0.5

#define param_scale_factor 1.23
#define param_smoothness 0.08
#define param_twist_amount 0.25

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
  vec3 rots[3];

  rots[0] = vec3(1.0, 0.0, 0.0);
  rots[1] = vec3(0.0, 0.0, 1.0);
  rots[2] = vec3(0.0, -1.0, 0.0);

  // infinite mirror in y direction
  p0.y = mirror_repeat(p0.y, -1.75, 1.75);
//   p0.x = mirror_repeat(p0.x, -1.75, 1.75);
//   p0.z = mirror_repeat(p0.z, -1.75, 1.75);

  vec3 box_pos = vec3(0.0, 0.0, 0.0);
  vec3 box_size = vec3(0.345, 0.2, 0.4);

  p0 -= box_pos;
  float displace = 2.7 * thingy;
  float d = sdRoundBox(p0, box_size, 0.06);
  vec3 p1 = p0;
  for (int i = 0; i < 3; i++) {
      mat3 rotation = rotationMatrix(PI / 2.0, rots[i]); //90 degrees
      p1 = rotation * p0;

      float scale = 1.0;
      float radius = param_smoothness;
      float smoothing = param_smoothness;

      for (int i = 0; i < 6; i++) {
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

struct RayMarchResult {
  vec3 color;
  vec3 normal;
  vec3 position;
  bool hit;
};

RayMarchResult do_raymarch(vec3 ro, vec3 rd, vec3 lightPosition)
{
  float d = raymarch(ro, rd);
  vec3 p = ro + rd * d;

  vec3 color = vec3(0.0);
  vec3 normal = vec3(0.0, 1.0, 0.0); // default normal

  if (d < MAX_DIST) {
    normal = getNormal(p);
    // a small amount of ambient light
    color += vec3(0.1, 0.1, 0.1);
    // diffuse light from the light source
    float diffuse = max(dot(normalize(lightPosition - p), normal), 0.0);
    color += diffuse * vec3(0.8, 0.8, 0.8);
    // specular light
    vec3 lightDir = normalize(lightPosition - p);
    vec3 viewDir = normalize(ro - p);
    vec3 reflectDir = reflect(-lightDir, normal);
    float specular = pow(max(dot(viewDir, reflectDir), 0.0), light_narrowness);
    color += specular * vec3(1.0, 1.0, 1.0);
  }
  return RayMarchResult(color, normal, p, d < MAX_DIST);
}

void main() {
  vec2 uv = gl_FragCoord.xy / iResolution.xy;
  uv -= 0.5;
  uv.x *= iResolution.x / iResolution.y;


  // Light Position
  float moving_camera_x = x_speed * sin(iTime / 2.0) * 7.0;
  float moving_camera_z = -z_speed * iTime;
  vec3 lightPosition =
      vec3(moving_camera_x - 4.0, 5.0, moving_camera_z - 10.0);

  // rotate the whole scene according to the mouse position
  // such that we always look at the center of the scene
  vec3 ro = vec3(0.0, 0.0, 9.0);
    float angle_x = -(2.0 * iMouse.x / iResolution.x - 1.0) * 6.28318530718; // 2 * PI
    float angle_y = -(2.0 * iMouse.y / iResolution.y - 1.0) * 6.28318530718; // 2 * PI
    mat3 rotation = rotationMatrix(angle_x, vec3(0.0, 1.0, 0.0)) *
                    rotationMatrix(angle_y, vec3(1.0, 0.0, 0.0));
    ro = rotation * (ro - vec3(0.0, 0.0, -1.0)) + vec3(0.0, 0.0, -1.0);

  vec3 rd = normalize(vec3(uv, -1.0));
  // rotate the ray direction
  rd = rotation * rd;
  // rotate the light positions
  lightPosition = rotation * lightPosition;

  vec3 color = vec3(0.0);

  RayMarchResult result = do_raymarch(ro, rd, lightPosition);
    
    // if we didn't hit anything add some diffuse light from the sky
        float skyDiffuse = max(dot(result.normal, vec3(0.0, 1.0, 0.0)), 0.0);
        color += skyDiffuse * vec3(0.5, 0.5, 0.8);

  const int MAX_REFLECTIONS = 2;
  for (int i = 0; i < MAX_REFLECTIONS; i++) {
    vec3 reflected_rd = reflect(rd, result.normal);
    result = do_raymarch(result.position + result.normal * 0.01, reflected_rd, lightPosition);
    color = mix(color, result.color, reflectivity);
  }

  gl_FragColor = vec4(color, 1.0);
}
