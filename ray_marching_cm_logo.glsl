precision highp float;

#define MAX_STEPS 500
#define MAX_DIST 1000.0
#define SURFACE_DIST 0.001

#define RED vec3(1.0, 0.0, 0.0)
#define BLUE vec3(0.0, 0.0, 1.0)
#define YELLOW vec3(1.0, 1.0, 0.0)
#define WHITE vec3(1.0, 1.0, 1.0)

const float RT2 = 1.4142135624;
const float RT2_2 = 0.7071067812;

#define param_extrude 16.5
#define param_roundness 0.1
#define param_material_speed 0.2

float sdCircle(in vec2 p, in float r)
{
    return length(p) - r;
}

float sdBox( in vec2 p, in vec2 b )
{
    vec2 d = abs(p)-b;
    return length(max(d,0.0)) + min(max(d.x,d.y),0.0);
}

vec2 rot45ACW(vec2 uv)
{
    return vec2(uv.x + uv.y, uv.x - uv.y) * RT2_2;
}

vec2 rot45CW(vec2 uv)
{
    return vec2(-uv.x + uv.y, uv.x + uv.y) * RT2_2;
}


float left_square(vec2 uv, float size)
{
    // sdf for rhombus
    uv = rot45ACW(uv);
    return sdBox(uv, vec2(size) * RT2_2);
}

vec4 colormap(float distance)
{
    float sign = distance < 0.0 ? 0.0 : 1.0;
    float d = fract(distance * 1.0);
    float red = sign * d;
    float blue = (1.0 - sign) * d;
    float green = abs(distance) < 0.02 ? 1.0 : 0.0;
    return vec4(red, green, blue, 1.0);
}

float sdSegment( in vec2 p, in vec2 a, in vec2 b )
{
    vec2 pa = p-a, ba = b-a;
    float h = clamp( dot(pa,ba)/dot(ba,ba), 0.0, 1.0 );
    return length( pa - ba*h );
}

// segment from 0,0 to h,h
float sdDiagonalSegment(in vec2 p, in float h)
{
    float alpha = clamp((p.x + p.y) / (2.0 * h), 0.0, 1.0);
    return length(p - alpha * vec2(h, h));
}

//  0,0
//   ______
//   |    /
//   |  /
//   |/
float tri(vec2 p, float h)
{
    float half_h = 0.5 * h;
    // reflect around x = -y
    bool tr = p.x > -p.y;
    p = tr ? p : -p.yx;
    
    if (p.y > 0.5 * h)
    {
        return length(vec2(p.x - clamp(p.x, -half_h, half_h), p.y - half_h));
    }
    else if(p.x > p.y)
    {
        //dist to segment from 0,0 to h,h, the dot products could be simplified probably
        return sdDiagonalSegment(p, half_h);
    }
    else
    {
        float dtop = -length(vec2(p.x - clamp(p.x, -half_h, half_h), p.y - half_h));
        float ddiag = -sdDiagonalSegment(p, half_h);
        return max(dtop, ddiag);
    }

    return 1000.0;
}

float subtract(in float a, in float b)
{
    return max(a, -b);
}

float trap(in vec2 p, in float h)
{
    float d_big = tri(p, h);
    float d_small = tri(p + vec2(0.25 * h, - 0.25 * h), h);
    // hmmm, might cause artefacts
    return subtract(d_big, d_small);
}

// Triangle pointing right
float right_tri(in vec2 p, in float h)
{
    // rotate the tri by -45
    p = rot45CW(p);
    float h_long = h * RT2;
    return tri(p, h_long);
}

float top_tri(in vec2 p, in float h)
{
    p = rot45ACW(p);
    float h_long = h / RT2;
    return tri(p, h_long);
}

float sdParallelogram( in vec2 p, float wi, float he, float sk )
{
    vec2 e = vec2(sk,he);
    p = (p.y<0.0)?-p:p;
    vec2  w = p - e; w.x -= clamp(w.x,-wi,wi);
    vec2  d = vec2(dot(w,w), -w.y);
    float s = p.x*e.y - p.y*e.x;
    p = (s<0.0)?-p:p;
    vec2  v = p - vec2(wi,0); v -= e*clamp(dot(v,e)/dot(e,e),-1.0,1.0);
    d = min( d, vec2(dot(v,v), wi*he-abs(s)));
    return sqrt(d.x)*sign(-d.y);
}

float end_leg(in vec2 p, in float h)
{
    return sdParallelogram(p, 0.5, 1.0, -1.0);
}

float cm_logo(in vec2 uv)
{

    float d1 = left_square(uv - vec2(-5.0, 0.0), 2.0);
    float d2 = trap(uv - vec2(-1.0, 0.0), 4.0);
    float d3 = right_tri(uv - vec2(-1.0, 0.0), 2.0);
    float d4 = tri(uv - vec2(1.0, -1.0), 2.0);
    float d5 = tri(uv - vec2(3.0, -1.0), 2.0);
    float d6 = top_tri(uv - vec2(4.5, 2.0), 5.0);
    float d7 = end_leg(uv - vec2(5.5, -1.0), 1.0);
     
    float d = min(min(min(min(min(min(d1, d2), d3), d4), d5), d6), d7);

    float d_dot1 = sdCircle(uv - vec2(0.0, -0.1), 0.35);
    float d_dot2 = sdCircle(uv - vec2(4.5, 1.0), 0.6);

    // remove the dots
    d = max(d, -d_dot1);
    d = max(d, -d_dot2);
    return d;
}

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
    return length(p) - radius;
}


float smoothmin(float a, float b, float k) {
  float h = clamp(0.5 + 0.5 * (b-a)/k, 0.0, 1.0);
  return mix(b, a, h) - k * h * (1.0 - h);
}

float scale(in float x, in float x_min, in float x_max, in float y_min, in float y_max)
{
  return (x - x_min) / (x_max - x_min) * (y_max - y_min) + y_min;
}


float opExtrusion( in vec3 p, in float h )
{
    float d = cm_logo(p.xy);
    vec2 w = vec2( d, abs(p.z) - h );
    return min(max(w.x,w.y),0.0) + length(max(w,0.0));
}

vec3 rotateY(in vec3 p, in float angle)
{
    float c = cos(angle);
    float s = sin(angle);
    return vec3(p.x * c - p.z * s, p.y, p.x * s + p.z * c);
}

const float SCALE_FACTOR = 7.0;
const float param_corner_radius = 0.1;

const float IRT3 = 0.5773502691896258;
const float RT3 = 1.7320508075688772;

ivec3 tile_coord(vec3 uv_rhom)
{
    return ivec3(int(floor(uv_rhom.x)),int(floor(uv_rhom.y)),int(floor(uv_rhom.z)));
}

// Barycentric coordinate, but with hexagonal symmetry
// i.e. a given coordinate always points toward the center of a larger
// hexagonal tile
// TODO this can surely be simplified by using a number of 
// reflections
vec3 barycentric_hex(vec3 uv_rhom, ivec3 t)
{
    vec3 f = fract(uv_rhom);
    // this flips coordinates so they work for 
    // up and down pointing tris
    bool upsidedown = (t.x + t.y + t.z) % 2  != 0;

    f.x = upsidedown ? 1.0 - f.x : f.x;
    f.y = upsidedown ? 1.0 - f.y : f.y;
    f.z = upsidedown ? f.z : 1.0 - f.z;

    // this rotates the orientation so that
    // successive tiles match corner colors
    int orientation_x = (100 + t.x) % 3;
    int orientation_y = (100 + t.y) % 3;

    // This is about as annoying as it can be! Why?
    if (!upsidedown)
    {
        if (orientation_x == 1)
        {
            f = f.zxy;
        }
        else if (orientation_x == 2)
        {
            f = f.yzx;
        }

        if (orientation_y == 1)
        {
            f = f.yzx;
        }
        else if (orientation_y == 2)
        {
            f = f.zxy;
        }
    }
    else
    {
        if (orientation_x == 0)
        {
            f = f.yxz;
        }
        else if (orientation_x == 1)
        {
            f = f.zyx;
        }
        else if (orientation_x == 2)
        {
            f = f.xzy;
        }

        if (orientation_y == 1)
        {
            f = f.yzx;
        }
        else if (orientation_y == 2)
        {
            f = f.zxy;
        }
    }
    
    return f;
}

// Normal barycentric coordinates, y points up for up-pointing triangles
// and down for down-pointing triangles
vec3 barycentric(vec3 uv_rhom, ivec3 t)
{
    bool upsidedown = (t.x + t.y + t.z) % 2  != 0;

    float x = upsidedown ? 1.0 - fract(uv_rhom.x): fract(uv_rhom.x);
    float y = upsidedown ? 1.0 - fract(uv_rhom.y): fract(uv_rhom.y);
    float z = upsidedown ? fract(uv_rhom.z) : 1.0 - fract(uv_rhom.z);
    return vec3(x,y,z);
}

vec3 rhombus_coords(vec2 screen_coord)
{
    vec2 uv = screen_coord/iResolution.xy;
    uv = 2.0 * uv  - 1.0;
    uv.x *= iResolution.x / iResolution.y;

    uv *= SCALE_FACTOR;

    // we are keeping y the same as we define the height as 1
    // therefore x is scaled by the ratio of base to height
    // b = 
    float x_scale = RT3 / 2.0;
    // the x is offset by the slope of the left ramp of the tri
    // for each y it increases by half the base
    float x_offset  = 0.5 * uv.y;
    vec3 uv_rhom = vec3(uv.x * x_scale - x_offset, uv.y, uv.x * x_scale + x_offset);

    return uv_rhom;
}

// play around with the removing various minus signs and abs to make cool stuff
float triSdfCool(vec3 b, vec3 p, float radius)
{
    vec3 diff = p - b;
    if (diff.x > 0.0 && diff.y > 0.0)
    {
        return abs(diff.z) - radius;
    }
    else if (diff.x > 0.0 && diff.z < 0.0)
    {
        return abs(diff.y) - radius;
    } 
    return abs(diff.x) - radius;
}

// also cool
float triSdfCool2(vec3 b, vec3 p, float radius)
{
    vec3 delta = p - b;
    if (delta.x > delta.y && delta.y > delta.z)
    {
        return abs(delta.z) - radius;
    }
    else if (delta.x > delta.y && delta.z < delta.y)
    {
        return delta.y - radius;
    }
    else if (delta.z > delta.x && delta.y < delta.z)
    {
        return delta.y - radius;
    }
    // shouldn't happen
    return 10000.0;
}


// Reminiscent of Islamic patterns
float triSdfCool3(vec3 b, vec3 p, float radius)
{
    float rh = radius; // 1/3 height, or distance from center to mid edge
    float rb = rh * 3.0; // half base, but in bary weirdness not euclid
    vec3 delta = b - p;
    float dx = -delta.z - rh;
    float dy = -delta.y - rh;
    float dz = -delta.x - rh;
    return min(abs(dx), min(abs(dy), abs(dz))); // todo distance to corners
}

// 6-sided asterisk ceneterd at p
float asteriskSdf(vec3 b, vec3 p, float radius)
{
    vec3 delta = b - p;
    return min(abs(delta.x), min(abs(delta.y), abs(delta.z))) - radius;
}

float hexagonSdf(vec3 b, vec3 p, float radius)
{
    vec3 delta = b - p;
    return max(abs(delta.x), max(abs(delta.y), abs(delta.z))) -  radius;
}

// The usual formula for a sphere ends up slightly squashed at the corners
float sphere(vec3 b, vec3 p, float radius)
{
    return length(b - p) - radius;
}

// I would have thought drawing a triangle would be the simplest thing
// but hey ho
float triSdf(vec3 b, vec3 p, float radius)
{
    float rh = radius; // 1/3 height, or distance from center to mid edge
    float rb = rh * 3.0; // half base, but in bary weirdness not euclid
    vec3 del = b - p;
    float dx = del.x - rh;
    float dy = del.y - rh;
    float dz = del.z - rh;
    float d_side = 1000.0;
    if (abs(del.y - del.x) < rb && del.z > rh)
    {
        d_side = dz;
    } else if (abs(del.y - del.z) < rb && del.x > rh)
    {
        d_side = dx;
    } else if (abs(del.x - del.z) < rb && del.y > rh)
    {
        d_side = dy;
    } else if (del.x < rh && del.y < rh && del.z < rh) {
        // inside the triangle, just pick closest side
        d_side = min(del.x, min(del.y, del.z));
    } else {
        //distance to corner
        vec3 px = del + vec3(rh * 2.0, -rh, -rh);
        vec3 py = del + vec3(-rh, rh * 2.0, -rh);
        vec3 pz = del + vec3(-rh, -rh, rh * 2.0);
        d_side = 0.8 * min(length(px), min(length(py), length(pz)));
    }
    return d_side;
}

int modulo(int x, int N){
    return (x % N + N) % N;
}

vec3 get_fake_cube_cols(ivec3 t)
{
    // to create "big" hexagonal tiles
    // then we have to do this:
    bool bright = modulo((t.x - t.y), 3) == 0;
    bool mid = modulo((t.x + t.z), 3) == 2;

    if (bright)
    {
        return vec3(1.0);
    }
    else if (mid)
    {
        return
         vec3(0.5);
    }
    return vec3(0.0);
}

vec3 scene_material(vec2 fragCoord)
{
    vec2 animated_point = vec2(32.0 + 200.0 * sin(iTime * param_material_speed / 13.0), 12.0  + 150.0 * sin(iTime * param_material_speed / 15.123));
    vec2 animated_point2 = vec2(53.0 + 120.0 * sin(iTime * param_material_speed / 9.0), 37.0  + 180.0 * sin(iTime * param_material_speed / 16.123));
    vec2 animated_point3 = vec2(12.0 + 100.0 * sin(iTime * param_material_speed / 11.0), 53.0  + 120.0 * sin(iTime * param_material_speed / 17.123));

    vec3 uv_rhom = rhombus_coords(fragCoord);
    vec3 mouse_rhom = rhombus_coords(iMouse.xy);
    vec3 anim_rhom = rhombus_coords(animated_point);
    vec3 anim_rhom2 = rhombus_coords(animated_point2);
    vec3 anim_rhom3 = rhombus_coords(animated_point3);

    // get triangle tile int coord
    ivec3 t = tile_coord(uv_rhom);
    ivec3 t_mouse = tile_coord(mouse_rhom);
    ivec3 t_anim = tile_coord(anim_rhom);
    ivec3 t_anim2 = tile_coord(anim_rhom2);
    ivec3 t_anim3 = tile_coord(anim_rhom3);

    // get barycentric coords    
    vec3 b = barycentric_hex(uv_rhom, t);
    vec3 b_mouse = barycentric_hex(mouse_rhom, t_mouse);
    vec3 b_anim = barycentric_hex(anim_rhom, t_mouse);
    vec3 b_anim2 = barycentric_hex(anim_rhom2, t_anim2);
    vec3 b_anim3 = barycentric_hex(anim_rhom3, t_anim3);

    vec3 fake_cube = get_fake_cube_cols(t);

    float d1 = triSdfCool3(b, b_anim, 0.3333 * 0.5);
    float d2 = triSdfCool(b, b_anim2, 0.3333 * 0.4);
    float d3 = triSdfCool(b, b_anim3, 0.01);

    vec3 col = mix(fake_cube, vec3(0.0, 0.2, 0.2), 1.0 - smoothstep(0.0, 0.08, d2));
    col = mix(vec3(0.0, 5.0, 5.9), col, smoothstep(0.0, 0.02, d1));
    return mix(vec3(0.3, 0.3, 0.4), col, smoothstep(0.0, 0.08, d3));
}

/////////////////////
////    SCENE   /////
/////////////////////
Object scene(vec3 p) { 
  Object o;

  float rear_plane = p.z;
  vec3 pr = rotateY(p.xzy - vec3(0.0, param_extrude * 0.5, 0.0), iTime / 2.0).xzy + vec3(0.0, 0.0, param_extrude * 0.5); // spin around y axis by -90 degrees
 float logo = opExtrusion(pr, param_extrude) - param_roundness;
  o.distance = logo; // smoothmin(logo, rear_plane, param_roundness);

  // get the color from a 2D scene
  o.color = scene_material(rot45CW(p.xx) * 10.0);

  return o; 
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

mat3 rotationMatrix(float angle, vec3 axis) {
  float c = cos(angle);
  float s = sin(angle);
  float oc = 1.0 - c;

  return mat3(oc * axis.x * axis.x + c, oc * axis.x * axis.y - s * axis.z, oc * axis.x * axis.z + s * axis.y,
              oc * axis.x * axis.y + s * axis.z, oc * axis.y * axis.y + c, oc * axis.y * axis.z - s * axis.x,
              oc * axis.x * axis.z - s * axis.y, oc * axis.y * axis.z + s * axis.x, oc * axis.z * axis.z + c);
}

void main() {
  vec2 uv = gl_FragCoord.xy/iResolution.xy;
  uv -= 0.5;
  uv.x *= iResolution.x / iResolution.y;

  // Light falls directly downwards for now
  vec3 lightDirectionDiffuse = normalize(vec3(0.3, 1.0, 1.0));
  vec3 lightDirectionSpecular = normalize(vec3(0.3, -1.0, 1.0));

  // rotate the whole scene according to the mouse position
  // such that we always look at the center of the scene
  vec3 ro = vec3(uv * 25.0, 200.0);
    float angle_x = -(2.0 * iMouse.x / iResolution.x - 1.0) * 6.28318530718; // 2 * PI
    float angle_y = -(2.0 * iMouse.y / iResolution.y - 1.0) * 6.28318530718; // 2 * PI
    mat3 rotation = rotationMatrix(angle_x, vec3(0.0, 1.0, 0.0)) *
                    rotationMatrix(angle_y, vec3(1.0, 0.0, 0.0));
    ro = rotation * (ro - vec3(0.0, 0.0, -1.0)) + vec3(0.0, 0.0, -1.0);

  vec3 rd = normalize(vec3(0.0, 0.0, -1.0));
  // rotate the ray direction
  rd = rotation * rd;

  Object o = raymarch(ro, rd);
  float d = o.distance;
  vec3 c = o.color;

  vec3 p = ro + rd * d;

  vec3 color = vec3(0.0);//scene_material(gl_FragCoord.xy / 5.0) * uv.y;
  if(d<MAX_DIST) {
    color = c;
    vec3 normal = getNormal(p);

    float diffuse = max(dot(normal, lightDirectionDiffuse), 0.0);
    float specular = 5.0 * pow(max(dot(normal, lightDirectionSpecular), 0.0), 8.0);
    float shadowsDiffuse = softShadows(p, lightDirectionDiffuse, 0.1, 5.0, 8.0);
    float shadowsSpecular = softShadows(p, lightDirectionSpecular, 0.1, 5.0, 8.0);

    vec3 specularCol = vec3(1.0, 1.0, 1.0) * specular;
    color -= diffuse + 0.5 * specularCol;
  }

  gl_FragColor = vec4(color, 1.0);
}
