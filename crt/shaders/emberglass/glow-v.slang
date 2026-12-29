#version 450

layout(std140, set = 0, binding = 0) uniform UBO
{
	mat4 MVP;
	vec4 OutputSize;
} global;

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
		sum += w * texture(Source, vTexCoord + vec2(0.0, float(i) * 1.5 * global.OutputSize.w));
		wsum += w;
	}
	FragColor = sum / wsum;
}
