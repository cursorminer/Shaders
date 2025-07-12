#define MAX_STEPS 500
#define MAX_DIST 200.0
#define SURFACE_DIST 0.001

#define RED vec3(1.0, 0.0, 0.0)
#define BLUE vec3(0.0, 0.0, 1.0)
#define YELLOW vec3(1.0, 1.0, 0.0)

#define CAPSULE_RATIO 3.5
#define param_hole_spacing 10.0
#define param_hole_offset 0.0
#define param_hole_proportion 0.66
#define wall_spacing 10.0

struct Object
{
  float distance;
  vec3 color;
};

Object minObj(in Object a, in Object b)
{
  Object result;
  result.distance = min(a.distance, b.distance);
  result.color = a.distance < b.distance ? a.color : b.color;
  return result;
}

float sdSphere(vec3 p, float radius) {
    float scale = 1.6 * sin(iTime / 2.12341);
    return length(p) - (radius * scale * scale );
}

// subtracting one shape from another
float subtract(float d1, float d2)
{
    return max(-d1, d2);
}

float smoothmin(float a, float b, float k) {
  float h = clamp(0.5 + 0.5 * (b-a)/k, 0.0, 1.0);
  return mix(b, a, h) - k * h * (1.0 - h);
}

// capsule currently has x axis as its long axis
// size.x = length
// size.y = radius
Object capsule(vec3 p, vec3 center, vec2 size, vec3 cl, vec3 cr)
{
    vec3 capsule_start = center;
    vec3 capsule_end = center;
    capsule_start.x += 0.5 * size.x;
    capsule_end.x -= 0.5 * size.x;

    vec3 capsule_dir = capsule_end - capsule_start;

    vec3 point_to_start = p - capsule_start;
    float square_dir = dot(capsule_dir, capsule_dir);
    float t = clamp(dot(point_to_start, capsule_dir) / square_dir, 0.0, 1.0);
    vec3 closest_point = capsule_start + t * capsule_dir;
    float dist_to_capsule = distance(p, closest_point);

    float radius = size.y;

    vec3 color = t < 0.5 ? cl : cr;
    Object result;
    result.distance = dist_to_capsule - radius;
    result.color = color;

    return result;
}


float fmod(in float a, in float b)
{
  return mod(a, b);
}

float scale(in float x, in float x_min, in float x_max, in float y_min, in float y_max)
{
  return (x - x_min) / (x_max - x_min) * (y_max - y_min) + y_min;
}

float bar(in vec3 p, in float r)
{
  return distance(p, vec3(p.x, 0.0, 0.0)) - r;
}

float holes(in vec3 p, in float spacing, in float proportion)
{
  float radius = spacing * proportion * 0.5;
  // a repeating grid in the yz direction
  // a horizonatal column at each grid point

    vec2 p2 = p.yz;
    vec2 id = round(p2/spacing);
    vec2  o = sign(p2-spacing*id); // neighbor offset direction
    
    float d = 1e20;
    for( int j=0; j<2; j++ )
    for( int i=0; i<2; i++ )
    {
        vec2 rid = id + vec2(i,j)*o;
        vec2 r = p2 - spacing*rid;
        d = min( d, bar(vec3(p.x, r.x, r.y),  radius));
    }
    return d;
}

  // which hole the capsule emerges from 
  // int i_start = 0;
  // int j_start = 12;

  // which hole the capsule disappears into
  // int i_end = 0;
  // int j_end = 4;
Object moving_capsule(in vec3 uv, in int i_start, in int j_start, in int i_end, in int j_end, in float speed, in vec3 color1, in vec3 color2)
{


    float initial_depth = param_hole_spacing * float(j_start);
    float final_depth = param_hole_spacing * float(j_end);
    float x_range = wall_spacing * 4.0;
    float depth_swap_factor = final_depth / initial_depth;

    // t ramps from -1 to 1 
    // the depth swaps at 0
    float t = 2.0 * fmod(iTime * speed, 1.0) - 1.0;

    float moving_x = t < 0.0 ? x_range * t : depth_swap_factor * t * x_range;
    float moving_z = t < 0.0 ? initial_depth : initial_depth * depth_swap_factor;

    // the radius of the capsule is set to just smaller than the smallest hole is 
    float hole_size = param_hole_spacing * param_hole_proportion;
    float hole_size_screen = hole_size / max(initial_depth, final_depth);
    float radius = hole_size_screen * 0.4;
    float length = CAPSULE_RATIO * radius;
    float compensated_length = length * moving_z;
    float compensated_radius = radius * moving_z;

    // the y coordinate also needs scaling by z to avoid changin the height of the capsule
    float y = float(i_start) * param_hole_spacing / initial_depth;
    float compensated_y = y * moving_z;

    Object c = capsule(uv, vec3(moving_x, compensated_y, -moving_z), vec2(compensated_length, compensated_radius), color1, color2);
    return c;
}

/////////////////////
////    SCENE   /////
/////////////////////
Object scene(vec3 p) { 

    Object c1 = moving_capsule(p, 0, 12, 0, 4, 0.5, RED, BLUE);
    Object c2 = moving_capsule(p, 1, 6, 1, 6, 0.4, YELLOW, BLUE);
    Object c3 = moving_capsule(p, -2, 6, -2, 6, -0.3, YELLOW, RED);

    float wall_left_distance = p.x + wall_spacing;
    float wall_right_distance = -(p.x - wall_spacing);
    
    float d_bar = holes(vec3(p.x, p.y + param_hole_offset, p.z), param_hole_spacing, param_hole_proportion);

    float walls = subtract(d_bar, min(wall_left_distance, wall_right_distance));
    Object wallObj;
    wallObj.distance = walls;
    wallObj.color = vec3(1.0, 1.0, 1.0);

    return minObj(wallObj, minObj(minObj(c1, c2),c3));
}

Object raymarch(vec3 ro, vec3 rd) {
  float dO = 0.0;
  vec3 color = vec3(0.0);

  for(int i = 0; i < MAX_STEPS; i++) {
    vec3 p = ro + rd * dO;
    Object o = scene(p);
    float dS = o.distance;

    dO += dS;

    if(dO > MAX_DIST) {
        break;
    }
    if (abs(dS) < SURFACE_DIST)
    {
      color = o.color;
    }
  }
  Object result;
  result.distance = dO;
  result.color = color;
  return result;
}

vec3 getNormal(vec3 p) {
  vec2 e = vec2(.01, 0);

  vec3 n = scene(p).distance - vec3(
    scene(p-e.xyy).distance,
    scene(p-e.yxy).distance,
    scene(p-e.yyx).distance);

  return normalize(n);
}

float softShadows(vec3 ro, vec3 rd, float mint, float maxt, float k ) {
  float resultingShadowColor = 1.0;
  float t = mint;
  for(int i = 0; i < 50 && t < maxt; i++) {
      float h = scene(ro + rd*t).distance;
      if( h < 0.001 )
          return 0.0;
      resultingShadowColor = min(resultingShadowColor, k*h/t );
      t += h;
  }
  return resultingShadowColor ;
}

void main() {
  vec2 uv = gl_FragCoord.xy/iResolution.xy;
  uv -= 0.5;
  uv.x *= iResolution.x / iResolution.y;

  // Light falls directly downwards for now
  vec3 lightDirectionDiffuse = normalize(vec3(0.3, 1.0, 0.0));
  vec3 lightDirectionDiffuse2 = normalize(vec3(0.0, 0.0, 2.0));
  vec3 lightDirectionSpecular = normalize(vec3(-1.0, 2.0, 1.5));

  // CAMERA
  vec3 ro = vec3(0.0, 0.0, 0.0);
  // negative z is into the picture
  vec3 rd = normalize(vec3(uv, -1.0));

  Object o = raymarch(ro, rd);
  float d = o.distance;
  vec3 c = o.color;

  vec3 p = ro + rd * d;

  vec3 color = vec3(0.0);

  if(d<MAX_DIST) {
    vec3 normal = getNormal(p);

    float diffuse = max(dot(normal, lightDirectionDiffuse), 0.0);
    float diffuse2 = max(dot(normal, lightDirectionDiffuse2), 0.0);
    float specular = pow(max(dot(normal, lightDirectionSpecular), 0.0), 22.0);
    float shadows = softShadows(p, lightDirectionDiffuse, 0.1, 5.0, 64.0);
    float shadows2 = softShadows(p, lightDirectionDiffuse2, 0.1, 5.0, 64.0);
    
    vec3 specularCol = vec3(1.0, 1.0, 1.0) * specular;
    color = c * max(diffuse, 0.3 * diffuse2) + specularCol * shadows * shadows2;
  }

  gl_FragColor = vec4(color, 1.0);
}
