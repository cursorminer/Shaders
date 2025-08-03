// PARAMS
#define sphere_scale 1.8
#define sphere_height 0.0
#define x_speed 1.0
#define z_speed 0.9
#define cuboid_radius 0.13
#define reflectivity 0.4
#define smoothness 0.01
#define light_narrowness 14.0
#define param_mirror_plane_y 4.0

// defines
#define MAX_STEPS 700
#define MAX_DIST 100.0
#define SURFACE_DIST 0.001

float smin( float a, float b, float k )
{
    k *= 1.0/(1.0-sqrt(0.5));
    float h = max( k-abs(a-b), 0.0 )/k;
    return min(a,b) - k*0.5*(1.0+h-sqrt(1.0-h*(h-2.0)));
}

float sdRoundBox( vec3 p, vec3 b, float r )
{
  vec3 q = abs(p) - b + r;
  return length(max(q,0.0)) + min(max(q.x,max(q.y,q.z)),0.0) - r;
}

float repeated_cuboid(vec3 p3, float s) {
  vec2 p = p3.xz;
  vec2 id = round(p / s);
  vec2 o = sign(p - s * id); // neighbor offset direction

  float d = 1e20;
  for (int j = 0; j < 2; j++)
    for (int i = 0; i < 2; i++) {
      vec2 rid = id + vec2(i, j) * o;
      vec2 r = p - s * rid;

      float size_horiz = 0.5;
      float size_vert = 0.1;
      float size_depth = 0.5;
      
      d = smin(d, sdRoundBox(vec3(r.x, p3.y, r.y), vec3(size_horiz, size_vert, size_depth), cuboid_radius), smoothness);
    }
  return d;
}

float mirror(float coord, float mirror_position) {
  return -abs(coord) + mirror_position;
}

float reflective_sphere_scene(vec3 p) {
  p.y = mirror(p.y, 2.0);
  p.x = mirror(p.x, 2.0);
  p.z = mirror(p.z, 3.0);

  vec3 sphere_pos = vec3(0.0, -sphere_height, 0.0);
  p -= sphere_pos;
  float sphere = length(p) - sphere_scale;
  return sphere;
}

float scene(vec3 p) {
  float plane1 = p.y;
  p.y -= 0.9;
  p.y = mirror(p.y, param_mirror_plane_y);
  vec3 pcubs = p;
  
  float cubs = repeated_cuboid(pcubs, 2.0);
  float moving_camera_z = -z_speed * iTime;
  p.z -= moving_camera_z;

  float sphere = reflective_sphere_scene(p);
  return smin(plane1, smin(cubs, sphere, smoothness), smoothness);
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
  vec2 e = vec2(0.001, 0);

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
  // if we are looking directly at the light, we make a glow effect
  vec3 light_glow = vec3(0.0, 2.2, 2.0);
  float light_intensity = max(dot(normalize(lightPosition - ro), normalize(rd)), 0.0);
  light_glow = light_glow * pow(light_intensity, light_narrowness);

  return RayMarchResult(color + light_glow, normal, p, d < MAX_DIST);
}

vec3 random3D() {
  return vec3(fract(sin(dot(gl_FragCoord.xyz, vec3(12.9898, 78.233, 45.164))) * 43758.5453),
               fract(sin(dot(gl_FragCoord.xyz, vec3(63.726, 12.9898, 78.233))) * 43758.5453),
               fract(sin(dot(gl_FragCoord.xyz, vec3(45.164, 63.726, 12.9898))) * 43758.5453));
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
  vec2 uv = gl_FragCoord.xy / iResolution.xy;
  uv -= 0.5;
  uv.x *= iResolution.x / iResolution.y;

  // Light Position
  float moving_camera_x = 0.0; // x_speed * (iTime / 2.0) * 7.0;
  float moving_camera_z = -z_speed * iTime;
  vec3 lightPosition =
      vec3(moving_camera_x - 2.0, 5.0, moving_camera_z - 10.0);

  vec3 ro = vec3(moving_camera_x, 2.0, moving_camera_z + 10.0);
  vec3 rd = normalize(vec3(uv, -1.0));

  vec3 color = vec3(0.0);

  RayMarchResult result = do_raymarch(ro, rd, lightPosition);

  const int MAX_REFLECTIONS = 9;
  for (int i = 0; i < MAX_REFLECTIONS; i++) {
    vec3 reflected_rd = reflect(rd, result.normal);
    result = do_raymarch(result.position + result.normal * 0.01, reflected_rd, lightPosition);
    if (!result.hit) {
      break;
    }
    color = mix(color, result.color, reflectivity);
  }

  fragColor = vec4(color, 1.0);
}
