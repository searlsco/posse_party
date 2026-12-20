import { portrait, surface } from './portrait.js'

// Coordinates are pixels in the 512 × 560 portrait. Sculpt the snout,
// cheeks, hat and ears at different depths so the nose leads each turn.
const vertex = `#version 300 es
uniform vec2 turn;
uniform float roll;
out vec2 pixel;
out float light;

${surface}
void main() {
  pixel = grid(64, 8.);
  float depth = 136. * dome(vec2(247,327), vec2(243,231))
              + 123. * dome(vec2(234,412), vec2(122,112))
              +  40. * dome(vec2(290,152), vec2(112,130))
              -  58. * dome(vec2(76,210), vec2(120,115))
              -  58. * dome(vec2(436,228), vec2(120,115));
  vec3 p = vec3(pixel - vec2(250,335), depth);
  p.xz = rotate(turn.x) * p.xz;
  p.yz = rotate(turn.y) * p.yz;
  p.xy = rotate(roll) * p.xy;
  light = 1. + (p.z - depth) * .002;
  vec2 screen = (p.xy + vec2(250,335) - vec2(256,280)) / vec2(288, -312);
  gl_Position = vec4(screen, -p.z / 512., 1.);
}`

const fragment = `#version 300 es
precision highp float;
uniform sampler2D portrait;
uniform vec2 gaze;
uniform float blink;
in vec2 pixel;
in float light;
out vec4 color;

vec4 fur(vec2 p) {
  return texture(portrait, p / vec2(512,560));
}

// Each iris sits on a rotating sphere. Reflections stay with the light
// source while the upper eyelid slides down over the eye.
vec3 eye(vec2 p, float side, float lid) {
  vec2 xy = p / 29.;
  vec3 normal = vec3(xy, sqrt(max(0., 1. - dot(xy,xy))));
  vec3 axis = normalize(vec3(gaze * vec2(.62,.33) + vec2(side * .04,0.), 1.));
  vec3 iris = normal - dot(normal,axis) * axis;
  float r = length(iris);
  float grain = sin(48. * atan(iris.y, iris.x) + 7. * r);
  vec3 brown = vec3(.36,.125,.065) * (.86 + grain * .14 + p.y * .025);
  brown *= 1. - .65 * smoothstep(.28,.385,r);
  brown = mix(vec3(.041,.026,.028), brown, smoothstep(.205,.24,r));
  vec3 sclera = vec3(.84,.56,.48) * (.38 + .62 * normal.z);
  vec3 surface = mix(brown, sclera, smoothstep(.38,.43,r));
  float glint = distance(xy, axis.xy * .57 - vec2(.095,.1));
  return surface * smoothstep(-2.,9.,lid)
       + vec3(.91,.91,.94) * (.56 * exp(-glint*glint*235.) + .12 * exp(-glint*glint*28.));
}

void main() {
  color = fur(pixel);
  bool left = pixel.x < 246.;
  vec2 p = pixel - (left ? vec2(174,316) : vec2(315,329));
  if (abs(p.x) < 28. && p.y > -33. && p.y < 17.) {
    float top = -11. + .16*p.x + .009*p.x*p.x;
    float bottom = 11. + .1*p.x - .016*p.x*p.x;
    float reach = max(0., bottom - top);
    float lid = top + blink * reach;
    float opening = min(p.y - lid, bottom - p.y);
    float coverage = smoothstep(-2.,2.,min(p.y + 32., bottom - p.y)) * smoothstep(0.,6.,reach);
    float fold = smoothstep(-32.,lid,p.y);
    vec3 skin = fur(pixel - vec2(0., fold * blink * reach)).rgb;
    vec3 iris = eye(p, left ? 1. : -1., p.y - lid);
    vec3 socket = mix(skin, iris, smoothstep(-1.,1.,opening));
    color.rgb = mix(color.rgb, socket, coverage);
  }
  color.rgb *= light;
}`

export function makeFace (canvas, image) {
  const context = portrait(canvas, image, vertex, fragment)
  if (!context) return null
  const { gl, program } = context
  const turn = gl.getUniformLocation(program, 'turn')
  const roll = gl.getUniformLocation(program, 'roll')
  const gaze = gl.getUniformLocation(program, 'gaze')
  const blink = gl.getUniformLocation(program, 'blink')

  return (yaw, pitch, tilt, x, y, closed) => {
    gl.uniform2f(turn, yaw, pitch)
    gl.uniform1f(roll, tilt)
    gl.uniform2f(gaze, x, y)
    gl.uniform1f(blink, closed)
    gl.clear(gl.COLOR_BUFFER_BIT)
    gl.drawArrays(gl.TRIANGLES, 0, 64 * 70 * 6)
  }
}
