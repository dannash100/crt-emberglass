#version 450

// Copyright (C) 2011-2024 Hyllian (scanlines and mask, MIT, see LICENSE-crt-hyllian), 2026 Daniel Nash. GPL-2.0-or-later.

// Scanlines, glow, mask, convergence fringe, halation, glint and curvature: the only full resolution pass.
// Scanline and mask shaping follow crt-hyllian (MIT, Hyllian). The fringe shifts the mask along with the picture on
// purpose: smearing the mask keeps small text solid at 640x480.
layout(std140, set = 0, binding = 0) uniform UBO
{
	mat4 MVP;
	vec4 OutputSize;
	vec4 AnalogPassSize;
	vec4 HaloPassSize;
	float CHROMA_OFFSET;
	float CHROMA_WOBBLE;
	float CHROMA_RADIAL;
	float CHROMA_VERT;
	float SCANLINES_STRENGTH;
	float BEAM_MIN_WIDTH;
	float MASK_STRENGTH;
	float BRIGHTBOOST;
	float H_OUTPUT_GAMMA;
	float DARK_BRIGHTBOOST;
	float DARK_GAMMA;
	float AUTO_BRIGHT;
	float AUTO_DARK;
	float GLOW_STRENGTH;
	float HALATION;
	float HALATION_WARMTH;
	float VIGNETTE;
	float GLINT_STRENGTH;
	float h_radius;
	float h_cornersize;
} global;

#pragma parameter CHROMA_OFFSET "Convergence Fringe (px)" 1.75 0.0 6.0 0.25
#pragma parameter CHROMA_WOBBLE "Fringe Wobble Amount" 1.0 0.0 1.0 0.05
#pragma parameter CHROMA_RADIAL "Fringe Worse At Edges" 0.5 0.0 3.0 0.05
#pragma parameter CHROMA_VERT "Fringe Vertical Amount" 0.25 0.0 1.0 0.05
#pragma parameter SCANLINES_STRENGTH "Scanline Strength" 0.51 0.0 1.0 0.01
#pragma parameter BEAM_MIN_WIDTH "Min Beam Width" 0.72 0.3 1.0 0.01
#pragma parameter MASK_STRENGTH "Mask Strength" 0.91 0.0 1.0 0.01
#pragma parameter BRIGHTBOOST "Brightboost" 0.64 0.3 2.0 0.01
#pragma parameter H_OUTPUT_GAMMA "Output Gamma" 2.2 1.0 3.0 0.05
#pragma parameter DARK_BRIGHTBOOST "Dark Scene Brightboost" 0.76 0.3 2.0 0.01
#pragma parameter DARK_GAMMA "Dark Scene Output Gamma" 2.05 1.0 3.0 0.05
#pragma parameter AUTO_BRIGHT "Auto Bright In Dark Scenes" 1.0 0.0 1.0 0.05
#pragma parameter AUTO_DARK "Dark Scene Threshold" 0.22 0.05 0.50 0.01
#pragma parameter GLOW_STRENGTH "Glow Strength" 0.12 0.0 1.0 0.01
#pragma parameter HALATION "Halation" 0.10 0.0 1.0 0.01
#pragma parameter HALATION_WARMTH "Halation Warmth" 0.35 0.0 1.0 0.05
#pragma parameter VIGNETTE "Edge Falloff" 0.15 0.0 0.6 0.01
#pragma parameter GLINT_STRENGTH "Glass Glint Strength" 0.10 0.0 0.5 0.01
#pragma parameter h_radius "Curvature Radius (10 = flattest)" 4.0 1.5 10.0 0.1
#pragma parameter h_cornersize "Corner Size" 0.06 0.01 1.0 0.01

#pragma stage vertex
layout(location = 0) in vec4 Position;
layout(location = 1) in vec2 TexCoord;
layout(location = 0) out vec2 vTexCoord;

void main()
{
	gl_Position = global.MVP * Position;
	vTexCoord = TexCoord;
}

#pragma stage fragment
layout(location = 0) in vec2 vTexCoord;
layout(location = 0) out vec4 FragColor;
layout(set = 0, binding = 2) uniform sampler2D AnalogPass;
layout(set = 0, binding = 3) uniform sampler2D GlowPass;
layout(set = 0, binding = 4) uniform sampler2D HaloPass;
layout(set = 0, binding = 5) uniform sampler2D Scene;

// Bicubic, because bilinear shows the halo's coarse grid as blocks on black.
vec4 haloSmooth(vec2 uv)
{
	vec2 p = uv * global.HaloPassSize.xy - 0.5;
	vec2 f = fract(p);
	p -= f;
	vec2 f2 = f * f;
	vec2 f3 = f2 * f;
	vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec2 g1 = (1.0 + 3.0 * f + 3.0 * f2 - 3.0 * f3) / 6.0 + w3;
	vec2 g0 = 1.0 - g1;
	vec2 a = (p - 0.5 + w1 / g0) * global.HaloPassSize.zw;
	vec2 b = (p + 1.5 + w3 / g1) * global.HaloPassSize.zw;
	return mix(mix(texture(HaloPass, a), texture(HaloPass, vec2(b.x, a.y)), g1.x),
		mix(texture(HaloPass, vec2(a.x, b.y)), texture(HaloPass, b), g1.x), g1.y);
}

void main()
{
	vec2 ctr = vTexCoord - 0.5;
	float edge = min(dot(ctr, ctr) * 4.0, 1.0);
	vec2 px = vTexCoord * global.OutputSize.xy;

	float r2 = global.h_radius * global.h_radius;
	vec2 uv = ctr * 2.0;
	uv = uv * sqrt((r2 - 1.0) / (r2 - dot(uv, uv))) * 0.5 + 0.5;

	float wob = sin(px.y * 0.037) * 0.45 + sin(px.y * 0.011 + 1.7) * 0.35 + sin(px.x * 0.019 + 0.6) * 0.20;
	float o = global.CHROMA_OFFSET * (1.0 + global.CHROMA_RADIAL * edge) * (1.0 + global.CHROMA_WOBBLE * wob);
	vec2 off = vec2(o, o * global.CHROMA_VERT * sign(ctr.y)) * global.OutputSize.zw;

	// One lane per colour gun: red, green, blue.
	vec3 gx = uv.x + vec3(-off.x, 0.0, off.x);
	vec3 gy = (uv.y + vec3(-off.y, 0.0, off.y)) * global.AnalogPassSize.y - 0.5;
	vec3 row = floor(gy);
	vec3 f = gy - row;
	vec3 y0 = (row + 0.5) * global.AnalogPassSize.w;
	vec3 y1 = y0 + global.AnalogPassSize.w;
	vec3 c0 = vec3(texture(AnalogPass, vec2(gx.r, y0.r)).r, texture(AnalogPass, vec2(gx.g, y0.g)).g, texture(AnalogPass, vec2(gx.b, y0.b)).b);
	vec3 c1 = vec3(texture(AnalogPass, vec2(gx.r, y1.r)).r, texture(AnalogPass, vec2(gx.g, y1.g)).g, texture(AnalogPass, vec2(gx.b, y1.b)).b);

	vec3 col;
	if (global.AnalogPassSize.y > 400.0)
		col = mix(c0, c1, f);
	else
	{
		vec3 w0 = mix(vec3(global.BEAM_MIN_WIDTH), vec3(1.0), c0);
		vec3 w1 = mix(vec3(global.BEAM_MIN_WIDTH), vec3(1.0), c1);
		vec3 d0 = global.SCANLINES_STRENGTH * f / (w0 * w0);
		vec3 d1 = global.SCANLINES_STRENGTH * (1.0 - f) / (w1 * w1);
		col = c0 * exp(-16.0 * d0 * d0) + c1 * exp(-16.0 * d1 * d1);
	}

	float dark = global.AUTO_BRIGHT * (1.0 - smoothstep(global.AUTO_DARK * 0.35, global.AUTO_DARK, texture(Scene, vec2(0.5)).r));
	col = col * mix(global.BRIGHTBOOST, global.DARK_BRIGHTBOOST, dark);
	col = pow(clamp(col, 0.0, 1.0), vec3(1.0 / mix(global.H_OUTPUT_GAMMA, global.DARK_GAMMA, dark)));

	// Magenta and green columns alternate; a shifted gun slides smoothly between them.
	vec3 lane = abs(mod(px.x - 0.5 + vec3(-o, 1.0, o), 2.0) - 1.0);
	col = mix(col, 1.0 - pow(1.0 - col, vec3(1.0 + 1.4 * global.MASK_STRENGTH)), lane);

	// Added in linear light after the mask, so it fills the dark columns the way scattered light does.
	vec4 halo = haloSmooth(uv);
	vec3 h = global.HALATION * halo.rgb * halo.rgb / (halo.rgb + 0.05) * vec3(1.0 + 0.3 * global.HALATION_WARMTH, 1.0, 1.0 - 0.3 * global.HALATION_WARMTH);
	h += global.GLOW_STRENGTH * texture(GlowPass, uv).rgb;
	col = sqrt(1.0 - (1.0 - col * col) * (1.0 - h));
	col *= 1.0 - global.VIGNETTE * edge;

	vec2 d = vTexCoord - vec2(0.32, 0.20);
	d.x *= global.OutputSize.x * global.OutputSize.w;
	float g = 1.0 - smoothstep(0.0, 0.40, length(d));
	float dth = fract(sin(dot(px, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	g = clamp(g * g + dth * 0.012, 0.0, 1.0);
	col += global.GLINT_STRENGTH * smoothstep(0.08, 0.45, halo.a) * g * (1.0 - col);


	vec2 aspect = vec2(1.0, global.OutputSize.y * global.OutputSize.z);
	float corner = global.h_cornersize * aspect.y;
	vec2 q = abs((2.0 * uv - 1.0) * aspect) - (aspect - corner);
	float border = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
	col *= 1.0 - smoothstep(-0.005, 0.005, border);

	// Handheld panels are often 6 bits per colour, which bands dark fades unless they are dithered to those steps.
	float ign = fract(52.9829189 * fract(dot(floor(px), vec2(0.06711056, 0.00583715))));
	vec3 stepped = floor(col * 63.75 + ign) / 63.75;
	col = mix(stepped, col, step(0.3, max(col.r, max(col.g, col.b))));

	FragColor = vec4(col, 1.0);
}
