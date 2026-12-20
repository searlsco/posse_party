import { portrait, surface } from './portrait.js'

const vertex = `#version 300 es
uniform vec3 turn;
uniform vec2 ears;
uniform float drop, breath, sniff, flop;
out vec2 pixel;
out float light;

${surface}
void main() {
  pixel = grid(114, 11.);
  // The muzzle projects well beyond the brow. The ears hinge behind it.
  float muzzle = smoothstep(.02, .62, dome(vec2(638,668), vec2(233,227)));
  float depth = 229. * dome(vec2(651,503), vec2(410,418))
              +  85. * dome(vec2(738,192), vec2(202,245));
  float nose = dome(vec2(638,658), vec2(148,152));
  depth = mix(depth, 322. + 33. * nose, muzzle);
  vec3 p = vec3(pixel - vec2(650,568), depth);
  bool left = pixel.x < 650.;
  vec2 hinge = left ? vec2(447,401) : vec2(873,433);
  float ear = dome(left ? vec2(324,295) : vec2(1002,339), vec2(207,189));
  float flick = ear * (left ? ears.x : -ears.y);
  p.z -= 120. * ear;
  vec2 tip = pixel - hinge;
  tip.xy = rotate(-flick) * tip;
  p.xy += tip - (pixel - hinge);
  p.z += 95. * abs(flick);

  // Inertia at the tip of the party hat, anchored at the brim.
  float hat = dome(vec2(808,54), vec2(259,229));
  p.xy += hat * vec2(48.,22.) * flop;
  p.y -= 20. * muzzle * sniff;
  p.z += 17. * muzzle * sniff;
  p.xz = rotate(turn.x) * p.xz;
  p.yz = rotate(turn.y) * p.yz;
  p.xy = rotate(turn.z) * p.xy;
  p.y += drop;

  // Let the cheek settle into the paw. The elbow, cup and tabletop stay put.
  float head = 1. - smoothstep(685.,881.,pixel.y);
  head *= 1. - smoothstep(285.,478.,abs(pixel.x - 650.)) * smoothstep(368.,614.,pixel.y);
  float chest = dome(vec2(600,661),vec2(548,235));
  vec2 pos = mix(pixel, p.xy + vec2(650,568), head);
  pos += vec2((pixel.x - 600.) * .094, -26.) * chest * breath;
  light = 1. + head * (.00061 * (p.z - depth) - turn.y * .17) + chest * breath * .07;
  // The canvas has 126 extra pixels above the portrait for the hat.
  gl_Position = vec4((pos - vec2(627,564)) / vec2(627,-690), -p.z / 740., 1.);
}`

const fragment = `#version 300 es
precision highp float;
uniform sampler2D portrait;
uniform vec2 gaze;
uniform float blink, wake;
in vec2 pixel;
in float light;
out vec4 color;

vec4 fur(vec2 p) {
  return texture(portrait, p / 1254., -.5);
}

// Recess the eyes under the original lids. A negative blink opens them wide.
vec3 socket(vec2 p, float side) {
  float x = p.x / 39.;
  float slope = x * side;
  float top = -10. + 17. * x*x + 4. * slope;
  float bottom = 18. - 12. * x*x + 3. * slope;
  float lift = min(0., blink) * 15. * (1. - x*x);
  float shut = max(0., blink) * (bottom - top);
  float lid = top + lift + .84 * shut;
  float rim = bottom - .16 * shut;
  float edge = min(p.y - lid, rim - p.y);
  float fold = smoothstep(-47.,lid,p.y);
  float y = p.y - (lid - top) * fold;
  if (p.y > rim) y = p.y + (bottom - rim) * (1. - smoothstep(rim,35.,p.y));
  vec3 skin = fur(pixel + vec2(0., y - p.y)).rgb;
  skin *= 1. - .46 * smoothstep(-3.,0.,edge);

  vec2 xy = p / 43.;
  vec3 n = vec3(xy, sqrt(max(0.,1.-dot(xy,xy))));
  vec3 axis = normalize(vec3(gaze * vec2(.61,.42) + vec2(side*.045,-.18),1.));
  float r = length(n - dot(n,axis)*axis);
  vec3 iris = mix(vec3(.022,.012,.012), vec3(.14,.041,.018), smoothstep(.27,.43,r));
  // Sample the bloodshot strip below the original pupil.
  vec2 vein = vec2(x * 26., 10. - 6. * x*x + .15*p.y);
  vec3 red = fur(pixel - p + vein).rgb * (.38 + .62*n.z);
  vec3 eye = mix(iris,red,smoothstep(.42,.52,r));
  eye *= smoothstep(-2.,12.,p.y - lid) * (.7 + .3*smoothstep(0.,6.,edge));
  float glint = distance(xy,axis.xy * .53 - vec2(.11,.12));
  eye += vec3(.79,.72,.64) * (.46 * exp(-glint*glint*230.) + .13 * exp(-glint*glint*32.));
  return mix(skin, eye, smoothstep(-1.,1.,edge) * smoothstep(0.,3.,rim-lid));
}

void main() {
  color = fur(pixel);
  bool left = pixel.x < 650.;
  vec2 p = pixel - (left ? vec2(530,489) : vec2(774,494));
  if (abs(p.x) < 39. && p.y > -47. && p.y < 35.) {
    float coverage = 1. - smoothstep(32.,39.,abs(p.x));
    color.rgb = mix(color.rgb, socket(p, left ? 1. : -1.), coverage * wake);
  }
  color.rgb *= light;
}`

export function morning (canvas, image) {
  // The eyes and mesh use source pixels. Upload the entire portrait even when
  // the browser has a smaller, display-sized copy of the inline image.
  const source = document.createElement('canvas')
  source.width = image.naturalWidth
  source.height = image.naturalHeight
  source.getContext('2d').drawImage(image, 0, 0, source.width, source.height)

  // Only the drawing buffer follows the display scale. Size it before WebGL
  // starts so switching between the still and the canvas never resizes it.
  const width = Math.min(source.width, Math.round(image.getBoundingClientRect().width * window.devicePixelRatio))
  canvas.height = Math.round(width * canvas.height / canvas.width)
  canvas.width = width
  const context = portrait(canvas, source, vertex, fragment)
  if (!context) return null
  const { gl, program } = context
  gl.enable(gl.DEPTH_TEST)
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE)
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE)
  gl.generateMipmap(gl.TEXTURE_2D)
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR)

  const uniform = name => gl.getUniformLocation(program, name)
  const turn = uniform('turn')
  const gaze = uniform('gaze')
  const ears = uniform('ears')
  const blink = uniform('blink')
  const wake = uniform('wake')
  const drop = uniform('drop')
  const breath = uniform('breath')
  const sniff = uniform('sniff')
  const flop = uniform('flop')

  return (pose, strength) => {
    gl.uniform3f(turn, pose.yaw || 0, pose.pitch || 0, pose.roll || 0)
    gl.uniform2f(gaze, pose.x || 0, pose.y || 0)
    gl.uniform2f(ears, pose.left || 0, pose.right || 0)
    gl.uniform1f(blink, pose.blink || 0)
    gl.uniform1f(wake, strength)
    gl.uniform1f(drop, pose.drop || 0)
    gl.uniform1f(breath, pose.breath || 0)
    gl.uniform1f(sniff, pose.sniff || 0)
    gl.uniform1f(flop, pose.flop || 0)
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT)
    gl.drawArrays(gl.TRIANGLES, 0, 114 * 114 * 6)
  }
}
