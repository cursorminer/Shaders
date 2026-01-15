#define PI 3.14159265
#define TAU 6.28318530718

#define x_slow_spin 0.125
#define z_slow_spin 0.258

#define fold_on true


#define corner_ball_size 0.05
#define cube_ball_size 0.15
#define plane_height -0.3

#define MAX_STEPS 200
#define MAX_DIST 30.0
#define SURFACE_DIST 0.001
#define INVRT3 0.5773502691896258
#define rot(P,A,a) ( mix( A*dot(P,A), P, cos(a) ) + sin(a)*cross(P,A))

const vec3 lightColor = vec3(0.6, 0.94, 1.0);

const  float s = 0.4;
const float h = sqrt(3.0)/2.0 * s;

const float sz = 0.05;
const float axis_len = 2.55;
const float magic_angle = acos(INVRT3); // ~54.7356 degrees
// positions of the points of base triangle
const vec3 p1 = vec3(4.0*h, 0.0, 0.0);
const vec3 p2 = vec3(-2.0*h,0.0, 3.0*s);
const vec3 p3 = vec3(-2.0*h, 0.0,-3.0*s);

// Heat map palette with 7 colors
const vec3 heatmap[7] = vec3[7](
    vec3(0.0, 0.0, 0.0),      // Black
    vec3(0.0, 0.0, 0.5),      // Dark Blue
    vec3(0.5, 0.0, 0.5),      // Purple
    vec3(1.0, 0.0, 0.0),      // Red
    vec3(1.0, 0.5, 0.0),      // Orange
    vec3(1.0, 1.0, 0.0),      // Yellow
    vec3(1.0, 1.0, 1.0)       // White
);

mat2 Rot(float a) {
    float s = sin(a);
    float c = cos(a);
    return mat2(c, -s, s, c);
}

vec3 rotate(in vec3 v, in vec3 axis, in float angle) {
  float s = sin(angle);
  float c = cos(angle);
  return v * c + cross(axis, v) * s + axis * dot(axis, v) * (1.0 - c);
}

void reflectPlane(inout vec3 p, vec3 n) {
    float d = dot(p, n);
    if (d > 0.0) {
        p -= 2.0 * d * n;
    }
}


float sdSegment(vec3 p, vec3 a, vec3 b) {
    vec3 pa = p - a;
    vec3 ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h);
}

float sdSphere(vec3 p, float radius) {
  return length(p) - radius;
}

vec3 projectToBoundedLine(in vec3 a, in vec3 b, in vec3 p)
{
    vec3 ab = b - a;
    float t = dot(p - a, ab) / dot(ab, ab);
    // this could be changed to max or min, depending on which end you want to be
    // the concave point or convex point, but in the end just a clamp is more convenient
    t = clamp(t, 0.0, 1.0);
    return a + t * ab;
}

float dot2(vec3 v) {
    return dot(v, v);
}

// IQ triangle SDF
float udTriangle( vec3 p, vec3 a, vec3 b, vec3 c )
{
  vec3 ba = b - a; vec3 pa = p - a;
  vec3 cb = c - b; vec3 pb = p - b;
  vec3 ac = a - c; vec3 pc = p - c;
  vec3 nor = cross( ba, ac );

  return sqrt(
    (sign(dot(cross(ba,nor),pa)) +
     sign(dot(cross(cb,nor),pb)) +
     sign(dot(cross(ac,nor),pc))<2.0)
     ?
     min( min(
     dot2(ba*clamp(dot(ba,pa)/dot2(ba),0.0,1.0)-pa),
     dot2(cb*clamp(dot(cb,pb)/dot2(cb),0.0,1.0)-pb) ),
     dot2(ac*clamp(dot(ac,pc)/dot2(ac),0.0,1.0)-pc) )
     :
     dot(nor,pa)*dot(nor,pa)/dot2(nor) );
}

float sdXAxis(vec3 p)
{
    float d = sdSegment(p, vec3(0), vec3(axis_len,0,0)) - 0.01;
    d = min(d, sdSegment(p, vec3(axis_len+sz,sz,-sz), vec3(axis_len+sz,-sz,sz)) - 0.01);
    d = min(d, sdSegment(p, vec3(axis_len+sz,-sz,-sz), vec3(axis_len+sz,sz,sz)) - 0.01);
    return d;
}

float sdZAxis(vec3 p)
{
    float d = sdSegment(p, vec3(0), vec3(0,0,axis_len)) - 0.01;

    // z shape at the end
    d = min(d, sdSegment(p, vec3(-sz,sz,axis_len+sz), vec3(sz,sz,axis_len+sz)) - 0.01);
    d = min(d, sdSegment(p, vec3(-sz,sz,axis_len+sz), vec3(sz,-sz,axis_len+sz)) - 0.01);
    d = min(d, sdSegment(p, vec3(-sz,-sz,axis_len+sz), vec3(sz,-sz,axis_len+sz)) - 0.01);
    return d;
}

float sdYAxis(vec3 p)
{
    return sdSegment(p, vec3(0), vec3(0,axis_len,0)) - 0.01;
}

float sdAxis(vec3 p)
{
    return min(sdXAxis(p), min(sdYAxis(p), sdZAxis(p)));
}

float sdSegment(vec2 p, vec2 a, vec2 b)
{
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h);
}

// distance to the line a b 
float sdEdge(vec2 p, vec2 a, vec2 b)
{
    vec2 ba = b - a;
    vec2 pa = p - a;
    float sign = -sign(ba.x * pa.y - ba.y * pa.x);
    return sign * length(pa - ba * dot(pa, ba) / dot(ba, ba));
}

float opExtrusion( in vec3 p, in float sdf, in float h )
{
    vec2 w = vec2( sdf, abs(p.z) - h );
  	return min(max(w.x,w.y),0.0) + length(max(w,0.0));
}

float sdRoom(vec3 p)
{
    float room_size = 6.5;
    float d_room = p.y - plane_height;
    d_room = min(d_room, p.z + room_size); // back wall
    d_room = min(d_room, p.x + room_size); // left wall
    d_room = min(d_room, -p.x + room_size); // right wall
    d_room = min(d_room, -p.z + room_size); // front wall
    return d_room;
}

float sdRootNot(vec2 uv)
{
    // // slowly rotate uv
    // float ar = iTime * 0.1;
    // float c = cos(ar);
    // float s = sin(ar);
    // mat2 rotr = mat2(c, -s, s, c);
    // uv = rotr * uv;

    vec2 ps[] = vec2[](
        vec2(4.0*h, 4.0 * s),
        vec2(-h, 1.5*s),
        vec2(h, s/2.0),
        vec2(h, -20.0*s)
    );

    float d = 1e10;
    float angle = TAU / 3.0;
    float c3 = cos(angle);
    float s3 = sin(angle);
    mat2 rot = mat2(c3, -s3, s3, c3);
    for (int i = 0; i < 3; i++)
    {
        uv = rot * uv;
        for(int i = 0; i < 3; i++)
        {
            vec2 a = ps[i];
            vec2 b = ps[i + 1];
            d = min(d, sdSegment(uv, a, b));
        }
    }
    d = min(d, sdSegment(uv, vec2(2.0*h/4.0, 0.0), vec2(-h/4.0, 0.0)));
    d = min(d, length(uv- vec2(-2.0*h/4.0, 0.0)) - 0.001);

    return d;
}

float sdBase(vec3 p, float m)
{
    float d_logo = sdRootNot(p.xz*0.9) - 0.1*m;
    float tri = udTriangle(p, p1, p2, p3) - 0.08 + 0.02 * sin(d_logo*5.0);
    return max(max(-d_logo, tri), p.y-0.1);
}

vec3 rotateAroundEdge(vec3 p, vec3 a, vec3 b, float angle)
{
    vec3 ab = normalize(b - a);
    vec3 center = (a + b) / 2.0;
    p -= center;
    p = rotate(p, ab, angle);
    p += center;
    return p;
}

float scene(vec3 p) {
    p.y += 0.8;

    float d_room = sdRoom(p);

    // if we are outside bounding volume of tetrahedron, return early
    if (p.y < -0.3 || p.y > 4.0 ||
        p.x < -3.5 || p.x > 3.5 ||
        p.z < -3.5 || p.z > 3.5)
    {
        return d_room;
    }

    float m = 0.5 * sin(iTime*0.5) + 0.5;

    float scalem = 1.0 - 0.25 * m;
    p *= scalem;

    float d_wedge = sdBase(p, m);

    vec3 ps1 = rotateAroundEdge(p, p1, p2, acos(1.0/3.0));
    d_wedge = min(d_wedge,sdBase(ps1, m));

    vec3 ps2 = rotateAroundEdge(p, p2, p3, acos(1.0/3.0));
    ps2.z *= -1.0;
    d_wedge = min(d_wedge,sdBase(ps2, m));

    vec3 ps3 = rotateAroundEdge(p, p1, p3, -acos(1.0/3.0));
    d_wedge = min(d_wedge,sdBase(ps3, m));

    return min(d_room, d_wedge) / scalem;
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
  vec2 e = vec2(.0001, 0);

  vec3 n =
      scene(p) - vec3(scene(p - e.xyy), scene(p - e.yxy), scene(p - e.yyx));

  return normalize(n);
}

float softShadows(vec3 ro, vec3 rd, float dl, float mint, float maxt) {

  float t = mint;
  for (int i = 0; i < 150 && t < maxt; i++) {
    float h = scene(ro + rd * t);
    if (h < 0.001)
      return 0.0;
    if (t > dl)
      break;
    t += h;
  }
  return 1.0 /  t ;
}

vec3 R(vec2 uv, vec3 p, vec3 l, float z) {
    vec3 f = normalize(l-p),
        r = normalize(cross(vec3(0,1,0), f)),
        u = cross(f,r),
        c = p+f*z,
        i = c + uv.x*r + uv.y*u,
        d = normalize(i-p);
    return d;
}


vec3 getColor(vec3 p)
{
  float eps = 0.1;
  p.y += 0.8;
if (sdRoom(p + vec3(0,0.0,0)) < 0.01)
  {
    return vec3(1.0, 0.8, 0.8);
  }

  return vec3(0.6);
}

vec3 doLighting(vec3 p, vec3 ro, vec3 normal, vec3 lightPosition, vec3 rd) {
    vec3 lightDirection = normalize(lightPosition - p);
    float lightDist = length(lightPosition - p);
    vec3 viewDirection = normalize(ro - p);

    float diffuseDot = dot(normal, lightDirection) * 0.5 + 0.5;
    float diffuseMax = max(0.0, dot(normal, lightDirection));
    float diffuseMix = mix(diffuseDot, diffuseMax, 0.8);

    vec3 halfVector = normalize(lightDirection + viewDirection);
    float blinnSpecular = pow(max(dot(normal, halfVector), 0.0), 128.0);

    vec3 col = getColor(p);
    float shadows = softShadows(p, lightDirection, lightDist, 0.01, 20.0);

    // Combine diffuse and specular
    vec3 diffuseComponent = lightColor * col * diffuseMix * (0.3 + shadows * 0.7);
    vec3 specularComponent = vec3(1.0, 0.95, 0.9) * blinnSpecular * shadows;

    return diffuseComponent + specularComponent * 0.8; // Control specular intensity
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {

    vec2 m = iMouse.xy/iResolution.xy;
    float t = iTime*.1;
    vec3 col = vec3(0);
    
    vec3 ro = vec3(0,0.8, -1)*4.;
    ro.yz *= Rot(-m.y*3.14+1.);
    ro.xz *= Rot(-m.x*6.2831+iTime*.09);
    ro.y = max(ro.y, -.9);

    vec2 uv = (fragCoord)/iResolution.xy-0.5;
    uv.x *= iResolution.x/iResolution.y;
    vec3 rd = R(uv, ro, vec3(0,0,0), 1.);

  float d = raymarch(ro, rd);
  vec3 p = ro + rd * d;

  vec3 color = vec3(0.01);

  if (d < MAX_DIST) {
    vec3 normal = getNormal(p);
    vec3 lightPosition = vec3(0.0, 0.3, 0.0);
 
    color = doLighting(p, ro, normal, lightPosition, rd);

    if (sdRoom(p + vec3(0,0.8,0)) > 0.01) {
        // make it shiny
        vec3 reflected_rd = reflect(rd, normal);
        float d_refl = raymarch(p + normal * 0.01, reflected_rd);
        vec3 p_refl = p + reflected_rd * d_refl;
        color = mix(color, doLighting(p_refl, ro, getNormal(p_refl), lightPosition, reflected_rd), 0.2);
    }
  }
  color = sqrt(color)*1.2;
  fragColor = vec4(color, 1.0);
}
