#version 450

// Copyright (C) 2022 DigiDwrf (NTSC filter weights), 2026 Daniel Nash. GPL-2.0-or-later, see LICENSE.

// Composite signal, phosphor afterglow, tube contrast and colour LUT, at twice the source width.
// The tap weights are crt-maximus-royale's ntsc_pass1 + ntsc_pass2 (GPL, DigiDwrf) integrated over each source pixel.
layout(std140, set = 0, binding = 0) uniform UBO
{
	mat4 MVP;
	vec4 SourceSize;
	vec4 OutputSize;
	uint FrameCount;
	float NTSC_AMOUNT;
	float NTSC_FRINGE;
	float NTSC_LINE;
	float NTSC_COLOR;
	float DITHER_BLEND;
	float RING_AMOUNT;
	float NOISE_AMOUNT;
	float SCURVE;
	float DARK_SCURVE;
	float SATURATION;
	float AUTO_BRIGHT;
	float AUTO_DARK;
	float AG_R;
	float AG_G;
	float AG_B;
} global;

#pragma parameter NTSC_AMOUNT "Composite Signal (0 = RGB)" 1.0 0.0 1.0 0.05
#pragma parameter NTSC_FRINGE "Composite Colour Fringe (2 = Maximus)" 2.0 0.0 4.0 0.1
#pragma parameter NTSC_LINE "Fringe Shift Per Line (deg)" 0.0 0.0 120.0 10.0
#pragma parameter NTSC_COLOR "Composite Colour Gain" 1.10 0.5 2.0 0.05
#pragma parameter DITHER_BLEND "Dither Blend" 0.0 0.0 1.0 0.05
#pragma parameter RING_AMOUNT "Edge Ringing" 0.24 0.0 1.0 0.02
#pragma parameter NOISE_AMOUNT "Analog Noise Floor" 0.008 0.0 0.08 0.002
#pragma parameter SCURVE "Tube Contrast Curve" 0.115 0.0 1.0 0.005
#pragma parameter DARK_SCURVE "Dark Scene Contrast Curve" 0.07 0.0 1.0 0.005
#pragma parameter SATURATION "Saturation" 0.93 0.5 1.5 0.01
#pragma parameter AUTO_BRIGHT "Auto Bright In Dark Scenes" 1.0 0.0 1.0 0.05
#pragma parameter AUTO_DARK "Dark Scene Threshold" 0.22 0.05 0.50 0.01
#pragma parameter AG_R "Afterglow Decay Red" 0.30 0.0 0.9 0.01
#pragma parameter AG_G "Afterglow Decay Green" 0.45 0.0 0.9 0.01
#pragma parameter AG_B "Afterglow Decay Blue" 0.18 0.0 0.9 0.01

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
#pragma format R8G8B8A8_SRGB
layout(location = 0) in vec2 vTexCoord;
layout(location = 0) out vec4 FragColor;
layout(set = 0, binding = 2) uniform sampler2D Source;
layout(set = 0, binding = 3) uniform sampler2D SamplerLUT1;
layout(set = 0, binding = 4) uniform sampler2D SceneFeedback;
layout(set = 0, binding = 5) uniform sampler2D AnalogPassFeedback;

const vec3 LUMA = vec3(0.2989, 0.5870, 0.1140);
const mat3 RGB2YIQ = mat3(0.2989, 0.5959, 0.2115, 0.5870, -0.2744, -0.5229, 0.1140, -0.3216, 0.3114);
const mat3 YIQ2RGB = mat3(1.0, 1.0, 1.0, 0.956, -0.272, -1.106, 0.621, -0.6474, 1.7046);

// x luma, y chroma, zw luma leaking into chroma (cos, sin), for the left and right half of a source pixel.
const vec4 LEFT[5] = vec4[](
	vec4( 0.0043, 0.0106, -0.0138,  0.0006),
	vec4( 0.2454, 0.3806,  0.0386, -0.0719),
	vec4( 0.7658, 0.5306,  0.0106,  0.0960),
	vec4(-0.0154, 0.1012, -0.0303, -0.0225),
	vec4( 0.0000, -0.0230, -0.0051, -0.0022));
const vec4 RIGHT[5] = vec4[](
	vec4( 0.0000, -0.0198,  0.0017, -0.0019),
	vec4(-0.0210, 0.1474,  0.0187, -0.0432),
	vec4( 0.9009, 0.5598,  0.0344,  0.0929),
	vec4( 0.1163, 0.3197, -0.0617, -0.0410),
	vec4( 0.0038, -0.0071,  0.0069, -0.0055));

vec3 grade(vec3 c)
{
	float b = c.b * 31.0;
	vec2 rg = vec2((c.r * 31.0 + 0.5) / 1024.0, (c.g * 31.0 + 0.5) / 32.0);
	vec3 lo = texture(SamplerLUT1, vec2(floor(b) / 32.0 + rg.x, rg.y)).rgb;
	vec3 hi = texture(SamplerLUT1, vec2(ceil(b) / 32.0 + rg.x, rg.y)).rgb;
	return mix(lo, hi, fract(b));
}

void main()
{
	float outx = floor(vTexCoord.x * global.OutputSize.x);
	float col = floor(outx * 0.5);
	bool right = outx - col * 2.0 > 0.5;
	float line = floor(vTexCoord.y * global.SourceSize.y);
	float step_ = global.SourceSize.x > 500.0 ? 2.0 : 1.0;

	// Sampling between two texels lets the bilinear unit melt dither for free.
	float x0 = col + 0.5 - 0.5 * global.DITHER_BLEND;

	vec3 tap[5];
	vec3 yiq = vec3(0.0);
	vec2 leak = vec2(0.0);
	for (int k = 0; k < 5; k++)
	{
		tap[k] = texture(Source, vec2((x0 + float(k - 2) * step_) * global.SourceSize.z, vTexCoord.y)).rgb;
		vec3 t = RGB2YIQ * tap[k];
		vec4 w = right ? RIGHT[k] : LEFT[k];
		yiq += t * w.xyy;
		leak += t.x * w.zw;
	}

	float a = 2.0943951 * mod(floor(col / step_), 3.0) + 1.0471976 + radians(global.NTSC_LINE) * mod(line, 3.0);
	float ca = cos(a);
	float sa = sin(a);
	yiq.yz += global.NTSC_FRINGE * vec2(leak.x * ca - leak.y * sa, leak.x * sa + leak.y * ca);
	yiq.yz *= global.NTSC_COLOR;

	vec3 c = mix(tap[2], YIQ2RGB * yiq, global.NTSC_AMOUNT);
	c += global.RING_AMOUNT * dot(tap[2] - tap[1] * 0.65 - tap[0] * 0.35, LUMA);

	float n = fract(sin(dot(vec2(outx, line) + float(global.FrameCount % 1024u), vec2(12.9898, 78.233))) * 43758.5453);
	c = clamp(c + global.NOISE_AMOUNT * (n - 0.5), 0.0, 1.0);

	float dark = global.AUTO_BRIGHT * (1.0 - smoothstep(global.AUTO_DARK * 0.35, global.AUTO_DARK, texture(SceneFeedback, vec2(0.5)).r));
	c = mix(c, c * c * (3.0 - 2.0 * c), mix(global.SCURVE, global.DARK_SCURVE, dark));
	c = clamp(mix(vec3(dot(c, LUMA)), c, global.SATURATION), 0.0, 1.0);

	vec3 lin = pow(grade(c), vec3(2.4));
	vec3 decay = pow(vec3(global.AG_R, global.AG_G, global.AG_B), vec3(2.2));
	FragColor = vec4(max(lin, texture(AnalogPassFeedback, vTexCoord).rgb * decay), 1.0);
}
