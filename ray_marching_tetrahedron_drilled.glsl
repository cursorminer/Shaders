#define PI 3.14159265
#define TAU 6.28318530718

#define morph_speed_shape 0.125
#define morph_speed_shrink 0.5

#define fold_on true

#define ball_size 0.1

#define plane_height -6.0

#define MAX_STEPS 200
#define MAX_DIST 140.0
#define SURFACE_DIST 0.001
#define INVRT3 0.5773502691896258
#define rot(P,A,a) ( mix( A*dot(P,A), P, cos(a) ) + sin(a)*cross(P,A))

// positions of the points
const vec3 p1 = vec3( -1,  1,  -1);
const vec3 p2 = vec3( 1, -1, -1);
const vec3 p3 = vec3(1,  1, 1);
const vec3 p4 = vec3(-1, -1,  1);

// positions of centers of the faces
const vec3 f1 = vec3( 1, -1, 1) / 3.0; // face opposite to p1
const vec3 f2 = vec3( 1, 1, -1) / 3.0; // face opposite to p2
const vec3 f3 = vec3(-1, 1,1) / 3.0; // face opposite to p3
const vec3 f4 = vec3(-1,-1,-1) / 3.0; // face opposite to p4

// positions of center of edges
const vec3 e12 = (p1 + p2) / 2.0;
const vec3 e23 = (p2 + p3) / 2.0;
const vec3 e34 = (p3 + p4) / 2.0;
const vec3 e41 = (p4 + p1) / 2.0;
const vec3 e13 = (p1 + p3) / 2.0;
const vec3 e24 = (p2 + p4) / 2.0;

// the basic repeating cell is defined by normals
// ponting from the 
// origin to p1
// origin to e12
// origin to f2
const vec3 np1 = normalize(p1);
const vec3 ne12 = normalize(e12);
const vec3 nf2 = normalize(f2);

// normals corresponding to edges
const vec3 n12 = normalize(vec3(1,-1,0));
const vec3 n23 = normalize(vec3(0,1,1));
const vec3 n34 = normalize(vec3(-1,-1,0));
const vec3 n41 = normalize(vec3(0,1,-1));
const vec3 n13 = normalize(vec3(1,0,1));

mat2 Rot(float a) {
    float s = sin(a);
    float c = cos(a);
    return mat2(c, -s, s, c);
}

void reflectPlane(inout vec3 p, vec3 n) {
    float d = dot(p, n);
    if (d > 0.0) {
        p -= 2.0 * d * n;
    }
}

float distanceToPlane(inout vec3 p, vec3 n, float d) {
    return dot(p, n) + d;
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

// SDF for an edge, which is invalid until you do the correct mirror symmetries
// to duplicate it round the polygon. I.e only valid for a wedge within an 
// angle of [0, 2PI/n]
float sdEdge(in vec3 p, in vec3 start, in vec3 end)
{
    vec3 proj = projectToBoundedLine(start, end, p);
    vec3 vecToLine = p - proj;
    float sign = length(p) < length(proj) ? -1.0 : 1.0;
    return sign * length(p - proj);
}

// IQ capsule between two points
float sdCapsule( vec3 p, vec3 a, vec3 b, float r )
{
  vec3 pa = p - a, ba = b - a;
  float h = clamp( dot(pa,ba)/dot(ba,ba), 0.0, 1.0 );
  return length( pa - ba*h ) - r;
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

vec2 rotate2D(vec2 uv, float s, float c)
{
    return mat2(c, -s, s, c) * uv;
}

mat3 rotationMatrix(float angle, vec3 axis) {
  float c = cos(angle);
  float s = sin(angle);
  float oc = 1.0 - c;

  return mat3(oc * axis.x * axis.x + c, oc * axis.x * axis.y - s * axis.z, oc * axis.x * axis.z + s * axis.y,
              oc * axis.x * axis.y + s * axis.z, oc * axis.y * axis.y + c, oc * axis.y * axis.z - s * axis.x,
              oc * axis.x * axis.z - s * axis.y, oc * axis.y * axis.z + s * axis.x, oc * axis.z * axis.z + c);
}

void tetrahedral_fold(inout vec3 p)
{
    reflectPlane(p, n12);
    reflectPlane(p, n13);
    reflectPlane(p, n34);
    reflectPlane(p, n23);
    reflectPlane(p, n12);
    reflectPlane(p, n34);
}

void folding(inout vec3 p)
{
    tetrahedral_fold(p);
}

float sdBoundingTet(vec3 p, vec3 f)
{
  // get the distance to the plane defined by c, e,fc
  // since we know that the nomrla to the face is the normal from the origin
  // then the distance to the face is just the distance to plane with normal 
  // distanceToPlane(p,normalize(f)) - length(f)

  // test this by rendering this sdf alone
  return distanceToPlane(p,normalize(f), -length(f));
}

float sdDrilledTet(vec3 p, vec3 c, vec3 e, vec3 fc)
{
  float d = MAX_DIST;
  // TODO we actually only need one side and one corner of the triangle to have a proper
  // SDF, the inner edges will be fine when reflected
  float tri = udTriangle(p, c, e, fc) - 0.02;

  // drill some holes
  vec3 n_cyl_1 = normalize(f2);
  float radius = min(length(e-fc), length(c-fc) * 0.85);
  float d_cyl_1 = sdCapsule(p, vec3(0), fc, radius);
  return min(max(tri, -d_cyl_1), d);
}

float softsquare(in float phase, in float smoothness, in float pw)
{
    float s1 = smoothstep(0.0, smoothness, phase);
    float s2 = smoothstep(pw, pw + smoothness, phase);
    return s1 - s2;
}


struct Obj
{
    float d;
    int matID;
};

Obj doIter(vec3 p, vec3 c, vec3 e, vec3 f, float shrink)
{
  float size = 1.0;
  int MAX_ITER = 12;
  vec3 p_iter = p;

  float d = MAX_DIST;
  float d_bound = length(c);

  int mat = -2;

  for (int i = 0; i < MAX_ITER; i++) {
    d = min(d, sdDrilledTet(p_iter, c, e, f) * size);

    if (d < SURFACE_DIST)
    {
      mat = 0;
      break;
    }
    if (length(p_iter) > d_bound)
    {
      mat = 1;
      break;
    }
    if (i == MAX_ITER - 1)
    {
      mat = 3;
      break;
    }

    size *= shrink;
    d_bound /= shrink;
    p_iter /= shrink;
  }
  return Obj(d, mat);
}

Obj scene(vec3 p) {
    float d = MAX_DIST;
    float scale = 1.5;
    p *= scale;

    float d_plane = p.y - plane_height;

    folding(p);

    d = sdBoundingTet(p, f2) / (scale*scale);
    //return min(d_plane, d);
    float phase = iTime * morph_speed_shape;
    float param_m = softsquare(fract(phase), 0.25, 0.25) + softsquare(fract(phase+0.35), 0.25, 0.75);
    vec3 c = p1;
    vec3 e = e12* param_m;
    vec3 f = f2;
    float shrink = 0.8 + sin(iTime * morph_speed_shrink) * 0.19;
    
    Obj o1 = doIter(p, c, e, f, shrink);

    // now do the rotated ones
    vec3 ctemp = c;
    c = f / 0.333333; // corner at face center
    e = e; // new edge is old edge scaled down by size of smaller tetrahedron
    f = ctemp * 0.33333; // new face center is old corner scaled down by size of smaller tetrahedron and fact that the face is 1/2 the distance to origin

    Obj o2 = doIter(p, c, e, f, shrink);
    return Obj(min(d_plane, min(o1.d, o2.d)) / scale, o1.d < o2.d ? o1.matID : o2.matID);
}

Obj raymarch(vec3 ro, vec3 rd) {
  float dO = 0.0;
  int mat = -2;
  for (int i = 0; i < MAX_STEPS; i++) {
    vec3 p = ro + rd * dO;
    Obj o = scene(p);
    float dS = o.d;
    mat = o.matID;

    dO += dS;

    if (dO > MAX_DIST || abs(dS) < SURFACE_DIST) {
      break;
    }
  }
  return Obj(dO, mat);
}

vec3 getNormal(vec3 p) {
  vec2 e = vec2(.0001, 0);

  vec3 n =
      scene(p).d - vec3(scene(p - e.xyy).d, scene(p - e.yxy).d, scene(p - e.yyx).d);

  return normalize(n);
}

float softShadows(vec3 ro, vec3 rd, float mint, float maxt, float k) {
  float resultingShadowColor = 1.0;
  float t = mint;
  for (int i = 0; i < 150 && t < maxt; i++) {
    float h = scene(ro + rd * t).d;
    if (h < 0.001)
      return 0.0;
    resultingShadowColor = min(resultingShadowColor, k * h / t);
    t += h;
  }
  return resultingShadowColor;
}

// Add these functions before your scene function
float hash3D(vec3 p) {
    return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float volumeNoise(vec3 p) {
    vec3 cell = floor(p);
    vec3 fade = smoothstep(0.0, 1.0, fract(p));
    
    // Sample 8 corners of the cell
    float c000 = hash3D(cell + vec3(0,0,0));
    float c001 = hash3D(cell + vec3(0,0,1));
    float c010 = hash3D(cell + vec3(0,1,0));
    float c011 = hash3D(cell + vec3(0,1,1));
    float c100 = hash3D(cell + vec3(1,0,0));
    float c101 = hash3D(cell + vec3(1,0,1));
    float c110 = hash3D(cell + vec3(1,1,0));
    float c111 = hash3D(cell + vec3(1,1,1));
    
    // Trilinear interpolation
    float x00 = mix(c000, c100, fade.x);
    float x01 = mix(c001, c101, fade.x);
    float x10 = mix(c010, c110, fade.x);
    float x11 = mix(c011, c111, fade.x);
    
    float y0 = mix(x00, x10, fade.y);
    float y1 = mix(x01, x11, fade.y);
    
    return mix(y0, y1, fade.z);
}

float fractalNoise(vec3 p) {
    float value = 0.0;
    float amplitude = 0.5;
    
    for(int i = 0; i < 4; i++) {
        value += amplitude * volumeNoise(p);
        p *= 4.0;
        amplitude *= 0.5;
    }
    return value;
}

vec3 marbleTexture(vec3 worldPos) {
    // Create marble veining pattern
    float veip1 = fractalNoise(worldPos * 6.1);
    float veip2 = fractalNoise(worldPos * 8.21);
    
    // Combine veins with sine waves for marble effect
    float pattern = sin((worldPos.y + veip1 * .0 + veip2) * 8.0) * 0.5 + 0.5;
    
    // Define marble colors
    vec3 baseColor = vec3(0.3, 0.3, 0.3);
    vec3 veinColor = vec3(0.6, 0.6, 0.6);
    
    return mix(veinColor, baseColor, pattern);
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

vec3 colForObj(in int id)
{
  if (id == 0)
    return vec3(1.0, 0.0,0.0);
  if (id == 1)
    return vec3(1.0, 1.0, 0.0);
  if (id == -1)
    return vec3(0.0);
  if (id == -2)
    return vec3(0.0, 1.0, 1.0);
  if (id == -3)
    return vec3(1.0, 0.0, 1.0);
  return vec3(0.0, 1.0, 1.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {

  vec2 m = iMouse.xy/iResolution.xy;
  float t = iTime*.1;
  vec3 col = vec3(0);
  
  vec3 ro = vec3(0, 1, -1)*2.;
  ro.yz *= Rot(-m.y*3.14159625+1.);
  ro.xz *= Rot(-m.x*6.2831+iTime*.05);
  ro.y = max(ro.y, -.9);

  vec2 uv = fragCoord/iResolution.y-0.5;
  vec3 rd = R(uv, ro, vec3(0,0,0), 1.);

  Obj o = raymarch(ro, rd);
  float d = o.d;
  int mat = o.matID;
  vec3 p = ro + rd * d;

  vec3 color = vec3(0.01);

  if (d < MAX_DIST) {
    vec3 normal = getNormal(p);
    vec3 lightPosition = vec3(24.0, 14.0, 23.0);
    vec3 lightDirection = normalize(lightPosition - p);
    vec3 viewDirection = normalize(ro - p);

    float diffuseDot = dot(normal, lightDirection) * 0.5 + 0.5;
    float diffuseMax = max(0.0, dot(normal, lightDirection));
    float diffuseMix = mix(diffuseDot, diffuseMax, 0.8);

    vec3 halfVector = normalize(lightDirection + viewDirection);
    float blinnSpecular = pow(max(dot(normal, halfVector), 0.0), 128.0);

    vec3 marbleColor = marbleTexture(p * 0.2) ;
    float shadows = softShadows(p, lightDirection, 0.01, 60.0, 20.0);

    // Combine diffuse and specular
    vec3 matcol = p.y < plane_height + 4.2 ? vec3(0.6) : colForObj(mat);
    vec3 diffuseComponent = matcol * marbleColor * diffuseMix * (0.3 + 0.6 * shadows);
    vec3 specularComponent = vec3(1.0, 0.95, 0.9) * blinnSpecular * shadows;
    
    color = diffuseComponent + specularComponent * 0.8; // Control specular intensity
  }
  color = sqrt(color)*1.2;
  fragColor = vec4(color, 1.0);
}
