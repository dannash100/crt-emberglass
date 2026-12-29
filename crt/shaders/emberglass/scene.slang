#version 450

// Renders 1x1: the smoothed scene brightness the auto-bright reads back.
layout(std140, set = 0, binding = 0) uniform UBO
{
	mat4 MVP;
	uint FrameCount;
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
layout(set = 0, binding = 2) uniform sampler2D Original;
layout(set = 0, binding = 3) uniform sampler2D SceneFeedback;

void main()
{
	float scene = 0.0;
	for (int j = 0; j < 12; j++)
		for (int i = 0; i < 16; i++)
			scene += dot(texture(Original, (vec2(i, j) + 0.5) / vec2(16.0, 12.0)).rgb, vec3(0.299, 0.587, 0.114));
	scene /= 192.0;
	float prev = texture(SceneFeedback, vec2(0.5)).r;
	FragColor = vec4(global.FrameCount < 2u ? scene : mix(prev, scene, 0.04), 0.0, 0.0, 1.0);
}
