#version 450

// Wide halation: light scattered inside the glass, far beyond the glow around each pixel.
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
layout(location = 0) in vec2 vTexCoord;
layout(location = 0) out vec4 FragColor;
layout(set = 0, binding = 2) uniform sampler2D Source;

void main()
{
	vec4 sum = vec4(0.0);
	float wsum = 0.0;
	for (int j = -4; j <= 4; j++)
		for (int i = -4; i <= 4; i++)
		{
			float r = length(vec2(i, j));
			float w = exp(-r / 1.1) * max(1.0 - r * r / 20.25, 0.0);
			sum += w * texture(Source, vTexCoord + vec2(i, j) * 2.0 * global.OutputSize.zw);
			wsum += w;
		}
	FragColor = sum / wsum;
}
