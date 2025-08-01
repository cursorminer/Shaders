/*
{
  "CATEGORIES" : [
    "Generator", "PATTERN", "Color"
  ],
  "ISFVSN" : "1",
  "INPUTS" : [
    {
      "NAME" : "wall_spacing",
      "TYPE" : "float",
      "DEFAULT" : 20.0,
      "MIN" : 0.0,
      "MAX" : 100.0,
      "LABEL" : "Wall spacing",
      "HINT" : "The distance between the walls"
    }
  ],
  "CREDIT" : "by CURSORMINER"
}
*/
#define MAX_STEPS 200
#define MAX_DIST 700.0
#define SURFACE_DIST 0.01

#define RED vec3(1.0, 0.0, 0.0)
#define BLUE vec3(0.0, 0.0, 1.0)
#define YELLOW vec3(1.0, 1.0, 0.0)
#define GREEN vec3(0.0, 1.0, 0.0)
#define WHITE vec3(1.0, 1.0, 1.0)

#define CAPSULE_RATIO 4.0
#define param_hole_spacing 20.0
#define param_hole_offset 0.0
#define param_hole_proportion 0.9
#define param_wall_spacing 25.0
#define soft_corners 0.4
#define param_warp_amount 0.5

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

float random (vec2 st) {
    return fract(sin(dot(st.xy,
                         vec2(12.9898,78.233)))*
        43758.5453123);
}

int randomInt (in vec2 st) {
    return int(floor(random(st) * 1000.0));
}

// returns 1.0, 2.0 or 3.0
float randomScale(vec2 st)
{
    float rand = random(st);
    
    if (rand < 0.33) {
        return 1.0;
    } else if (rand < 0.66) {
        return 2.0;
    } else {
        return 3.0;
    }
}

vec3 randomColor(in vec2 st) {
    float rand = random(st);
    if (rand < 0.2) {
        return RED;
    } else if (rand < 0.4) {
        return BLUE;
    } else if (rand < 0.6) {
        return GREEN;
    } else if (rand < 0.8) {
        return WHITE;
    } else {
        return YELLOW;
    }

}

float sdSphere(vec3 p, float radius) {
    float scale = 1.6 * sin(TIME / 2.12341);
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

// This one works out the difference function without using the subtract
float holes2(in vec3 p, in float spacing, in float proportion, in float wall_x, in float wall_thickness)
{
  float radius = spacing * proportion * 0.5;
  float wall_start = wall_x - wall_thickness * 0.5;
  float wall_end = wall_x + wall_thickness * 0.5;

  // repeating grid in the yz direction, centered on 0,0
  vec2 p2 = p.yz / spacing;
  vec2 id = round(p2);
  vec2 pRepYZ = (p2 - id) * spacing; 
  vec3 pRep = vec3(p.x, pRepYZ.x, pRepYZ.y);

  // the distance to the axis running through the center of the hole
  // the axis is located at p.x, spacing/ 2, spacing/2
  float distance_to_hole_axis = distance(pRep, vec3(p.x, 0.0, 0.0));
  float distance_to_wall = abs(p.x - wall_x) - wall_thickness * 0.5;

// outside the hole
  if (distance_to_hole_axis >= radius)
  {
    return max(distance_to_wall, radius - distance_to_hole_axis);
  }
  else
  {
  // else inside the hole
      if (p.x > wall_end)
    {
      // the hypotenuse of the trianlge formed by the distance to the hole axis and the distance to the wall
      return sqrt(pow(distance_to_wall, 2.0) + pow(radius - distance_to_hole_axis , 2.0));
    }
    else if (p.x < wall_start)
    {
      return sqrt(pow(distance_to_wall, 2.0) + pow(radius - distance_to_hole_axis, 2.0));
    }
    else
    {
      // inside the hole and the wall
      return radius - distance_to_hole_axis;
    }
  }
}

Object moving_capsule(in vec3 uv, in vec4 capsule_hole_indices, in float speed)
{
  float i_left = capsule_hole_indices.x;
  float j_left = -capsule_hole_indices.y;
  float i_right = capsule_hole_indices.z;
  float j_right = -capsule_hole_indices.w;

    float initial_depth = abs(param_hole_spacing * j_left);
    float final_depth = abs(param_hole_spacing * j_right);
    // travel far enough to get disappear into the wall
    float x_range = 3.0 * max(initial_depth, final_depth);
    float depth_swap_factor = final_depth / initial_depth;

    // t ramps from 0 to 1
    // the depth swaps at half the x distance, but this is not the time as we want the speeds to be proportional to the screen distance
    float t = fmod(TIME * speed / 5., 1.0);

    float t_swap = depth_swap_factor / (1.0 + depth_swap_factor);

    float moving_x = t < t_swap ? 
        scale(t, 0.0, t_swap, -x_range, 0.0) :
        scale(t, t_swap, 1.0, 0.0, x_range);
    float moving_z = t < t_swap ? initial_depth : final_depth;

    // the radius of the capsule is set to just smaller than the smallest hole is 
    float hole_size = param_hole_spacing * param_hole_proportion;
    float hole_size_screen = hole_size / max(initial_depth, final_depth);
    float radius = hole_size_screen * 0.3;
    float length = CAPSULE_RATIO * radius;
    float compensated_length = length * moving_z;
    float compensated_radius = radius * moving_z;

    // the y coordinate also needs scaling by z to avoid changin the height of the capsule
    float y = float(i_left) * param_hole_spacing / initial_depth;
    float compensated_y = y * moving_z;

    // color is based on the start and end hole indices, as these do not change
    vec3 color1 = randomColor(vec2(i_left, j_left));
    vec3 color2 = randomColor(vec2(i_right, j_right));

    Object c = capsule(uv, vec3(moving_x, compensated_y, -moving_z), vec2(compensated_length, compensated_radius), color1, color2);
    return c;
}

Object moving_capsule2(in vec3 uv, in vec4 capsule_hole_indices, in float speed)
{
  float i_left = capsule_hole_indices.x;
  float j_left = capsule_hole_indices.y;
  float i_right = capsule_hole_indices.z;
  float j_right = capsule_hole_indices.w;

// t goes from 0 to 1, and is used to calculate the position of the capsule
  float t = fmod(TIME * speed / 5., 1.0);
  float x_range = param_wall_spacing; 

  // moving_x is the x position of the capsule, which moves from -x_range to x_range in "real" coordinates
  float moving_x = scale(t, 0.0, 1.0, -x_range, x_range);

  vec3 uv_t = uv;

  // capsule y pos is at i by divided by j so that he scaling of the coordinates will move it to the correct position
  // z is at one so it will scale to j
  vec3 capsule_pos = vec3(moving_x, param_hole_spacing * i_left / j_left, param_hole_spacing * 1.0);
  float scale_factor = 1.0;
  if (uv.x < 0.0) {
    // scale all the coordinates up by j left
    scale_factor = j_left;
    // but we want moving_x unaffected so scale that down
  } else {
    // scale all the coordinates up by j right
    scale_factor = j_right;
    // but we want moving_x unaffected so scale that down
  }
  // shrink the coords to scale the capsule position
  uv_t /= scale_factor;

  // color is based on the start and end hole indices, as these do not change
  vec3 color1 = randomColor(vec2(i_left, j_left));
  vec3 color2 = randomColor(vec2(i_right, j_right));

// we want the radius to be small enough to fit in the smallest hole
  float hole_size = param_hole_spacing * param_hole_proportion;
  float radius = hole_size * 0.3 / max(j_left, j_right);
  float length = CAPSULE_RATIO * radius;

  Object c = capsule(uv_t, capsule_pos, vec2(length, radius), color1, color2);
  // scale the distance back up by the scale factor
  c.distance *= scale_factor;
  return c;
}

/////////////////////
////    SCENE   /////
/////////////////////
Object scene(vec3 p) { 
  const int NUM_CAPSULES = 15;
  vec2 generator_coords[NUM_CAPSULES] = vec2[](
    vec2(0.0, 1.0), vec2(1.0, 1.0), vec2(1.0, 3.0), vec2(2.0, 3.0),
    vec2(1.0, 5.0), vec2(2.0, 5.0), vec2(3.0, 5.0), vec2(4.0, 5.0),
    vec2(-1.0, 1.0), vec2(-1.0, 3.0), vec2(-2.0, 3.0),
    vec2(-1.0, 5.0), vec2(-2.0, 5.0), vec2(-3.0, 5.0), vec2(-4.0, 5.0)
  );

  vec4 capsule_hole_indices = vec4(0.0, 4.0, 0.0, 6.0);
  Object combined_capsules = moving_capsule2(p, capsule_hole_indices, 0.7);

  for (int capsule_index = 0; capsule_index < 15; capsule_index++) {
    vec2 generator_coord = generator_coords[capsule_index];

    float random_scale_1 = randomScale(vec2(generator_coord.x, generator_coord.y + float(capsule_index)));
    float random_scale_2 = randomScale(vec2(generator_coord.x  + float(capsule_index), generator_coord.y));

    vec4 capsule_hole_indices = vec4(generator_coord * random_scale_1, generator_coord * random_scale_2);
    Object next_capsule = moving_capsule(p, capsule_hole_indices, random(generator_coord));
    combined_capsules = minObj(next_capsule, combined_capsules);
  }

  float wall_x_mirrored = abs(p.x);

  float wall_thickness = 0.1 * param_hole_spacing;
  
  float wallRight = holes2(vec3(wall_x_mirrored, p.y + param_hole_offset, p.z), param_hole_spacing, param_hole_proportion, param_wall_spacing, wall_thickness);

  Object wallObj;
  wallObj.distance = wallRight - soft_corners;
  wallObj.color = vec3(1.0, 1.0, 1.0);

  return minObj(combined_capsules, wallObj);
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

vec3 rotate(in vec3 v, in vec3 axis, in float angle) {
  float s = sin(angle);
  float c = cos(angle);
  return v * c + cross(axis, v) * s + axis * dot(axis, v) * (1.0 - c);
}

void main() {
  vec2 uv = gl_FragCoord.xy/RENDERSIZE.xy;
  uv -= 0.5;
  uv.x *= RENDERSIZE.x / RENDERSIZE.y;

  // Light falls directly downwards for now
  vec3 lightDirectionDiffuse = normalize(vec3(-0.3, 1.0, 0.0));
  vec3 lightDirectionDiffuse2 = normalize(vec3(0.0, 0.0, -2.0));
  vec3 lightDirectionSpecular = normalize(vec3(-1.0, 2.0, -1.5));

  // CAMERA
  vec3 ro = vec3(0.0, 0.0, 0.0);
  // extra fish eye rotation
  float warp_angle = param_warp_amount * 3.14159 * distance(uv, vec2(0.0, 0.0));
  vec3 axis_angle = normalize(vec3(uv.x, uv.y, 0.0));
  // rotate uv around the z axis -90 degrees
  axis_angle = rotate(axis_angle, vec3(0.0, 0.0, 1.0), 3.14159 * 0.5);

  vec3 rd = normalize(vec3(uv.x, uv.y, 1.0));  
  // use the mouse to rotate the camera
  float mouse_angle_x = iMouse.x / RENDERSIZE.x * 3.14159 * 2.0;
  rd = rotate(rd, axis_angle, mouse_angle_x);
  // rotate around uv by y ange
  float mouse_angle_y = iMouse.y / RENDERSIZE.y * 3.14159 * 2.0;
  rd = rotate(rd, vec3(uv, 0.0), mouse_angle_y);
  // apply the warp angle

  rd = rotate(normalize(rd), axis_angle, warp_angle);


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
    float shadows = softShadows(p, lightDirectionDiffuse, 0.1, 15.0, 64.0);
    float shadows2 = softShadows(p, lightDirectionDiffuse2, 0.1, 15.0, 64.0);
    
    vec3 specularCol = vec3(1.0, 1.0, 1.0) * specular;
    color = c * max(diffuse, 0.3 * diffuse2) + specularCol * shadows * shadows2;
  }

  gl_FragColor = vec4(color, 1.0);
}
