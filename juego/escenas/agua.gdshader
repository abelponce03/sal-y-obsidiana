shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Mar de colores planos con espuma en la costa. `costa` guarda la distancia a tierra, calculada una vez.
uniform sampler2D costa : filter_linear, repeat_disable;
uniform float medio = 7.0;
varying vec2 p;
void vertex() { p = VERTEX.xz; }
void fragment() {
	float d = texture(costa, p / (2.0 * medio) + 0.5).r * 3.0;
	float o1 = sin(p.x * 1.7 + TIME * 0.6 + sin(p.y * 1.3 + TIME * 0.35) * 1.2);
	float o2 = sin(p.y * 2.3 - TIME * 0.5 + sin(p.x * 1.1 - TIME * 0.3) * 1.4);
	float onda = (o1 + o2) * 0.25;
	vec3 bajo = vec3(0.35, 0.83, 0.79);
	vec3 medio_c = vec3(0.10, 0.60, 0.68);
	vec3 hondo = vec3(0.045, 0.34, 0.47);
	float q = d + onda * 0.13;
	vec3 c = mix(bajo, medio_c, smoothstep(0.10, 0.75, q));
	c = mix(c, hondo, smoothstep(0.7, 2.6, q));
	float linea = 0.16 + 0.10 * sin(TIME * 0.9 + p.x * 0.7);
	float espuma = smoothstep(0.045, 0.0, abs(q - linea)) * 0.75 + smoothstep(0.05, 0.0, d) * 0.9;
	float brillo = smoothstep(0.93, 1.0, o1 * o2) * smoothstep(0.5, 1.5, d) * 0.35;
	c = mix(c, vec3(1.0), clamp(espuma + brillo, 0.0, 1.0));
	float borde = smoothstep(medio * 0.62, medio * 0.98, length(p));
	ALBEDO = mix(c, vec3(0.063, 0.196, 0.243), borde);
}
