// Portraits use their original pixel coordinates for both the mesh and texture.
export const surface = `float dome(vec2 centre, vec2 radius) {
  vec2 p = (pixel - centre) / radius;
  float h = max(0., 1. - dot(p, p));
  return h * h;
}

mat2 rotate(float angle) {
  float c = cos(angle), s = sin(angle);
  return mat2(c, -s, s, c);
}

vec2 grid(int columns, float spacing) {
  // Two triangles per cell, addressed directly from the vertex ID.
  const vec2 corners[6] = vec2[6](vec2(0,0), vec2(1,0), vec2(0,1),
                                vec2(0,1), vec2(1,0), vec2(1,1));
  int cell = gl_VertexID / 6;
  return spacing * (vec2(cell % columns, cell / columns) + corners[gl_VertexID % 6]);
}
`

export function portrait (canvas, image, vertex, fragment) {
  const gl = canvas.getContext('webgl2', { antialias: false })
  if (!gl) return null

  const program = gl.createProgram()
  for (const [type, source] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]]) {
    const shader = gl.createShader(type)
    gl.shaderSource(shader, source)
    gl.compileShader(shader)
    if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(shader))
    gl.attachShader(program, shader)
    gl.deleteShader(shader)
  }
  gl.linkProgram(program)
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(program))
  gl.useProgram(program)

  gl.bindTexture(gl.TEXTURE_2D, gl.createTexture())
  // Match the canvas's premultiplied alpha so translucent whiskers blend into the chest.
  gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true)
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, image)
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR)
  return { gl, program }
}
