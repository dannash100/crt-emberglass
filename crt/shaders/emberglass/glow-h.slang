#version 450

// Keeps the highlights in rgb and carries plain brightness in alpha for the glass glint.
layout(std140, set = 0, binding = 0) uniform UBO
{
	mat4 MVP;
	vec4 OutputSize;
	float GLOW_WHITEPOINT;
	float GLOW_ROLLOFF;
} global;

#pragma parameter GLOW_WHITEPOINT "Glow Whitepoint" 0.9 0.5 1.1 0.02
#pragma parameter GLOW_ROLLOFF "Glow Rolloff" 2.0 1.2 6.0 0.1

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

void main()
{
	vec4 sum = vec4(0.0);
	float wsum = 0.0;
	for (int i = -4; i <= 4; i++)
	{
		float w = exp(-0.18 * float(i * i)) * (1.0 - float(i * i) / 25.0);
		vec3 c = texture(Source, vTexCoord + vec2(float(i) * 1.5 * global.OutputSize.z, 0.0)).rgb;
		vec3 hot = pow(clamp(c / global.GLOW_WHITEPOINT, 0.0, 1.0), vec3(global.GLOW_ROLLOFF));
		sum += w * vec4(hot, sqrt(dot(c, vec3(0.299, 0.587, 0.114))));
		wsum += w;
	}
	FragColor = sum / wsum;
}
