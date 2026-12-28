shader_type spatial;
render_mode cull_disabled;

// height() must stay identical to Lava.height() in scripts/lava.gd.
uniform bool waves = false;
uniform float tide = 0.0;
uniform float phase = 0.0;
uniform float frozen = 0.0;
varying vec3 world;

float height(vec2 p) {
	float d = -p.y;
	float h = 0.42 + 0.09 * sin(p.x * 0.9 + phase * 1.3) + 0.07 * sin(d * 1.1 - phase * 1.7);
	if (waves) {
		if (d > 18.0 && d < 27.0) {
			float s = sin((d - 18.0) / 9.0 * 6.2831853);
			h += tide * 1.35 * smoothstep(0.2, 0.8, s * s);
		} else if (d >= 31.0 && d <= 41.0) {
			float u = (d - 31.0) / 10.0;
			h += mix(-1.2 * sin(u * 3.1415927), 4.0 * u, tide);
		}
	}
	return h;
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = world.xz;
	float h = height(p);
	float e = 0.15;
	VERTEX.y = h;
	NORMAL = normalize(vec3(height(p - vec2(e, 0)) - height(p + vec2(e, 0)), 2.0 * e,
		height(p - vec2(0, e)) - height(p + vec2(0, e))));
	world.y = h;
}

void fragment() {
	vec2 p = world.xz * 0.55;
	vec2 flow = vec2(noise(p + phase * 0.12), noise(p.yx - phase * 0.1 + 7.0));
	float n = 0.6 * noise(p * 1.3 + flow * 2.2 + phase * 0.08) + 0.4 * noise(p * 3.1 - flow * 1.5);
	float lift = clamp((world.y - 0.4) * 0.12, -0.15, 0.3);
	vec3 hot = mix(vec3(0.62, 0.06, 0.03), vec3(1.0, 0.34, 0.04), smoothstep(0.25, 0.55, n + lift));
	hot = mix(hot, vec3(1.0, 0.80, 0.25), smoothstep(0.58, 0.78, n + lift));
	vec3 glass = mix(vec3(0.20, 0.12, 0.38), vec3(0.45, 0.42, 0.85), smoothstep(0.3, 0.7, n + lift));
	float vein = smoothstep(0.04, 0.0, abs(n - 0.5));
	ALBEDO = mix(hot * 0.45, glass, frozen);
	EMISSION = mix(hot * 0.75, glass * 0.18 + vec3(0.5, 0.75, 1.0) * vein * 0.5, frozen);
	ROUGHNESS = mix(0.9, 0.18, frozen);
	SPECULAR = mix(0.1, 0.6, frozen);
}
