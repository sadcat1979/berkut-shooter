shader_type canvas_item;

// Animated deep-space backdrop: layered parallax stars, drifting nebulae
// and a slowly passing ringed gas giant. WebGL2 / GL Compatibility friendly.

uniform float flow = 1.0;
uniform float planet_alpha = 0.85;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return v;
}

float star_layer(vec2 uv, float scale, float spd, float density, float seed) {
	vec2 p = vec2(uv.x * 0.5625, uv.y) * scale;
	p.y += TIME * spd * flow;
	vec2 id = floor(p);
	vec2 f = fract(p) - 0.5;
	float h = hash21(id + seed);
	float on = step(1.0 - density, h);
	vec2 off = (vec2(hash21(id + seed + 3.1), hash21(id + seed + 7.7)) - 0.5) * 0.62;
	float d = length(f - off);
	float size = mix(0.035, 0.09, hash21(id + seed + 11.3));
	float tw = 0.62 + 0.38 * sin(TIME * (1.2 + h * 6.0) + h * 40.0);
	return on * smoothstep(size, 0.0, d) * tw;
}

void fragment() {
	vec2 uv = UV;

	// Deep space gradient
	vec3 col = mix(vec3(0.012, 0.016, 0.055), vec3(0.045, 0.020, 0.095), smoothstep(0.0, 1.0, uv.y));
	col = mix(col, vec3(0.012, 0.035, 0.085), smoothstep(0.35, 1.0, uv.x) * 0.55);

	// Nebulae
	vec2 nuv = vec2(uv.x * 0.5625, uv.y) * vec2(2.6, 3.8);
	nuv.y += TIME * 0.016 * flow;
	float n1 = fbm(nuv + vec2(1.7, 5.2));
	float n2 = fbm(nuv * 1.9 + vec2(8.3, 2.8) + n1 * 1.25);
	float cloud = smoothstep(0.44, 0.84, n1 * 0.62 + n2 * 0.5);
	vec3 neb = mix(vec3(0.30, 0.09, 0.56), vec3(0.04, 0.33, 0.52), smoothstep(0.32, 0.72, n2));
	col += neb * cloud * 0.62;
	float wisp = smoothstep(0.62, 0.92, n2);
	col += vec3(0.45, 0.28, 0.75) * wisp * 0.18;

	// Far, mid and near star layers
	float s1 = star_layer(uv, 64.0, 0.55, 0.36, 1.0);
	float s2 = star_layer(uv, 38.0, 1.45, 0.30, 7.0);
	float s3 = star_layer(uv, 19.0, 3.60, 0.26, 13.0);
	col += vec3(0.72, 0.84, 1.0) * s1 * 0.85;
	col += vec3(0.95, 0.93, 0.90) * s2 * 1.05;
	col += vec3(0.70, 0.88, 1.0) * s3 * 1.25;

	// Gas giant drifting down the screen on a long loop
	float cyc = fract(TIME * 0.0125 * flow + 0.30);
	vec2 pc = vec2(0.76, mix(-0.55, 1.55, cyc));
	vec2 pd = vec2((uv.x - pc.x) * 0.5625, uv.y - pc.y);
	float pr = 0.235;
	float pdist = length(pd);
	if (pdist < pr + 0.08) {
		// Atmosphere glow
		float halo = exp(-max(pdist - pr, 0.0) * 24.0);
		col += vec3(0.22, 0.36, 0.85) * halo * 0.34 * (1.0 - smoothstep(pr - 0.012, pr + 0.012, pdist) * 0.35);
	}
	if (pdist < pr) {
		float z = sqrt(max(pr * pr - pdist * pdist, 0.0));
		vec3 n = normalize(vec3(pd / pr, z / pr));
		vec3 ld = normalize(vec3(-0.55, -0.45, 0.70));
		float diff = clamp(dot(n, ld), 0.0, 1.0);
		float bands = fbm(vec2(n.x * 2.5, n.y * 7.0) + vec2(3.0, 1.0));
		float stripes = sin(n.y * 21.0 + bands * 5.5) * 0.5 + 0.5;
		vec3 pcol = mix(vec3(0.10, 0.09, 0.30), vec3(0.38, 0.26, 0.68), stripes);
		pcol = mix(pcol, vec3(0.12, 0.50, 0.78), smoothstep(0.62, 0.95, stripes) * 0.55);
		float lit = 0.05 + 0.95 * smoothstep(0.0, 0.55, diff);
		vec3 surf = pcol * lit;
		surf += vec3(0.35, 0.5, 1.0) * pow(1.0 - clamp(n.z, 0.0, 1.0), 3.0) * 0.35 * (0.3 + diff);
		// Soft edge
		float edge = smoothstep(pr, pr - 0.012, pdist);
		col = mix(col, surf, planet_alpha * edge * 0.88);
	}

	// Subtle vignette to frame the playfield
	vec2 vc = (uv - 0.5) * vec2(1.0, 1.0);
	float vig = smoothstep(0.42, 0.85, length(vc * vec2(1.15, 1.0)));
	col *= 1.0 - vig * 0.42;

	COLOR = vec4(col, 1.0);
}
