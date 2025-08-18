precision highp float;

#define param_wobble_amount_x 0.8 // how much the pole wobbles
#define param_wobble_amount_y 0.8 // how much the pole wobbles
#define param_wobble_speed_x 1.0 // how fast the pole wobbles
#define param_wobble_speed_y 2.0 // how fast the pole wobbles

#define param_logo_rotation_speed 0.2 // how fast the logo rotates
#define param_logo_expansion_speed 0.7 // how fast the logo expands down the tube

// TODO sync the pulsation of the wobble to the flash of the fills

#define param_inv_scale 2.0 // The radial width of the 1/x scale
#define param_rad_scale 0.33 // the radial repetition of the logo
#define param_ang_scale 2.0 // the angular repetition of the logo
#define param_outline_width 0.04 // outline of the logo
#define param_fill_mix 0.5 // toto wire up to what is now softsquare

#define MAX_STEPS 200
#define MAX_DIST 100.0
#define SURFACE_DIST 0.01

#define TAU 6.2831853072
const float RT2 = 1.4142135624;
const float RT2_2 = 0.7071067812;
const vec3 color1 = vec3(0.2, 1.3, 1.3); // Cyan
const vec3 color2 = vec3(0.1); // Grey

// Logo
float sdCircle(in vec2 p, in float r)
{
    return length(p) - r;
}

// Logo
float sdBox( in vec2 p, in vec2 b )
{
    vec2 d = abs(p)-b;
    return length(max(d,0.0)) + min(max(d.x,d.y),0.0);
}
// Logo
vec2 rot45ACW(vec2 uv)
{
    return vec2(uv.x + uv.y, uv.x - uv.y) * RT2_2;
}
 // Logo
vec2 rot45CW(vec2 uv)
{
    return vec2(-uv.x + uv.y, uv.x + uv.y) * RT2_2;
}

// Logo
float left_square(vec2 uv, float size)
{
    // sdf for rhombus
    uv = rot45ACW(uv);
    return sdBox(uv, vec2(size) * RT2_2);
}

// Logo
// segment from 0,0 to h,h
float sdDiagonalSegment(in vec2 p, in float h)
{
    float alpha = clamp((p.x + p.y) / (2.0 * h), 0.0, 1.0);
    return length(p - alpha * vec2(h, h));
}

// Logo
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
// Logo 
float subtract(in float a, in float b)
{
    return max(a, -b);
}
// Logo 
float trap(in vec2 p, in float h)
{
    float d_big = tri(p, h);
    float d_small = tri(p + vec2(0.25 * h, - 0.25 * h), h);
    // hmmm, might cause artefacts
    return subtract(d_big, d_small);
}
// Logo 
// Triangle pointing right
float right_tri(in vec2 p, in float h)
{
    // rotate the tri by -45
    p = rot45CW(p);
    float h_long = h * RT2;
    return tri(p, h_long);
}
// Logo 
float top_tri(in vec2 p, in float h)
{
    p = rot45ACW(p);
    float h_long = h / RT2;
    return tri(p, h_long);
}
// Logo 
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
// Logo 
float end_leg(in vec2 p, in float h)
{
    return sdParallelogram(p, 0.5, 1.0, -1.0);
}
// Logo 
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

float lineSd(vec2 uv, vec2 pA, vec2 pB)
{
    vec2 pa = pA - uv;
    vec2 pb = pB - uv;
    vec2 ab = pB - pA;
    return length(pa - ab * dot(pa, ab) / dot(ab, ab));
}

// Bound 2d sdf for a 1/x curve
float invSdf(vec2 uv)
{
    uv = abs(uv);
    // the mid point of the 1/x curve
    vec2 mid = vec2(1.0, 1.0);
    // the point on the  1/x curve that corresponds to the y coordinate of p
    vec2 py = vec2(1.0/uv.y, uv.y);
    // ditto for x
    vec2 px = vec2(uv.x, 1.0 / uv.x);
    float d_line1 = lineSd(uv, mid, py);
    float d_line2 = lineSd(uv, mid, px);

    // since we know the curve is convex, we know that we can step at 
    // least to the minimum of the distance these two lines without hitting the curve
    float d = min(d_line1, d_line2);

    bool isInside = uv.y < 1.0 / uv.x; 
    return isInside ? -d : d;
}

// 3d sdf for 1/r curve  where r is distance to y axis
float invSdf3D(vec3 p, in float radius) {
    float r = length(p.xz) / radius;
    return invSdf(vec2(r, p.y));
}

float softsquare(in float phase, in float smoothness, in float pw)
{
    float s1 = smoothstep(0.0, smoothness, phase);
    float s2 = smoothstep(pw, pw + smoothness, phase);
    return s1 - s2;
}

vec2 polar_coords(vec2 uv)
{
  return vec2(atan(uv.x, uv.y), length(uv));
}

vec2 polar_tiles(vec2 ar, vec2 scale, float is_top)
{
    float f_ang = fract(scale.y * ar.x / TAU - iTime * param_logo_rotation_speed);

    float spiral_size = 1.0 / (ar.y * scale.x);
    float f_rad = fract(spiral_size + is_top * iTime * param_logo_expansion_speed);
    return vec2(f_ang, f_rad);
}

float spiral(vec2 uv, vec2 scale, float is_top)
{
    vec2 ar = polar_coords(uv);
    vec2 pol_tile = polar_tiles(ar, scale, is_top);
    // scale so the logo fits
    float width_scale = 14.0 + 2.0 * param_outline_width;
    pol_tile.x = pol_tile.x * width_scale - width_scale * 0.5;
    float height_scale = 4.0 + 2.0 * param_outline_width;
    pol_tile.y = pol_tile.y * height_scale - height_scale * 0.5;

    float flash = softsquare(fract(iTime * 0.2), 0.3, 0.2);

    float logo_d = cm_logo(vec2(pol_tile.x, pol_tile.y));

    float r = length(uv); // redundant as also calced in polar_tiles
    float blur = 0.04 + param_outline_width * r;
    float outline = smoothstep(0.0, blur, abs(logo_d - param_outline_width));

    float filled =  smoothstep(0.0, blur, logo_d - param_outline_width);

    return mix(outline, filled, flash);
}

struct Object
{
  float distance;
  vec3 color;
};

vec2 bumps_random(vec2 uv)
{
  // create some random bumps
  float t = iTime * 0.5;
  float noise = 2.0 * sin(uv.x * 10.0 + t) * 0.1 + cos(uv.y * 10.0 + t) * 0.1;
  return uv + vec2(noise);
}

vec2 bumps_vanes(vec2 uv)
{
  // create some random bumps
  float angle = atan(uv.y, uv.x);
  float radius = length(uv);

  float n_bumps = 6.0;
   radius = radius * 1.0 +  0.05 * sin(angle * n_bumps + iTime * 0.5);
  return vec2(cos(angle) * radius, sin(angle) * radius);
}


/////////////////////
////    SCENE   /////
/////////////////////
Object scene(vec3 p) { 
  Object o;

  p.z = -p.z; // hide the "seam" for non integer angular tiling
  // bumps
  //p.xz = bumps_random(p.xz);


  // wobble the x and z coordinates with y
  p.x += sin(iTime * param_wobble_speed_x + p.y * 2.0) * param_wobble_amount_x;
  p.z += cos(iTime * param_wobble_speed_y + p.y * 2.0) * param_wobble_amount_y;

  // mirror the scene vertically around y = alot
  float mirror_pos = 12.3; // TODO make this a multiple of the height of the logo somehow.
  float is_top = sign(-p.y + mirror_pos);
  p.y = -abs(-p.y + mirror_pos) + mirror_pos;
  o.distance = invSdf3D(p, param_inv_scale);

  vec2 spi_scale = vec2(param_rad_scale, param_ang_scale);

  float pattern = spiral(p.xz, spi_scale, is_top);
  o.color = mix(color1, color2, pattern);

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

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
  vec2 uv = fragCoord.xy/iResolution.xy;
  uv -= 0.5;
  uv.x *= iResolution.x / iResolution.y;

  vec3 lightDirectionDiffuse = normalize(vec3(-5.3, 3.0, -5.0));
  vec3 lightDirectionSpecular = lightDirectionDiffuse;
  vec3 lightDirectionGlow = normalize(vec3(0.0, -1.0, 0.0));

  vec3 ro = vec3(0.0, 3.0, -12.0);
  vec3 rd = normalize(vec3(uv, 1.0));

  // rotate the view via the mouse
  rd *= rotationMatrix(-2.0 * iMouse.y /iResolution.y + 0.5, vec3(1.0, 0.0, 0.0)); 

  Object o = raymarch(ro, rd);
  float d = o.distance;
  vec3 c = o.color;

  vec3 p = ro + rd * d;

  vec3 color = vec3(0.0);

  if(d<MAX_DIST) {
    vec3 normal = getNormal(p);

    float diffuse = 0.5 * dot(normal, lightDirectionDiffuse) + 0.5;
    float specular = pow(max(dot(normal, lightDirectionSpecular), 0.0), 22.0);

    vec3 specularCol = vec3(0.5, 1.0, 1.0) * specular;
    color = c * diffuse + specularCol;

    float fog = exp(-0.1 * d);
    color = mix(vec3(0.0),color, fog);

    // saturate
    color = sqrt(color);
  }

  fragColor = vec4(color, 1.0);
}
