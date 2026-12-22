shader_type canvas_item;

#include "res://scenes/combat/art/pixel_art.gdshaderinc"

// 바위벽이 땅에서 솟는 연출. 기둥을 sink 텍셀만큼 내리고 땅과 만나는 앞 두 모서리 아래는 가린다. 둘레의 흙은 제자리에 둔다.
// 기둥 옆면은 수직이라 아래로 옮겨 자르기만 해도 땅에 묻힌 모양과 같다. 자리는 draw_rock_wall.py의 치수와 같다.
uniform float sink = 0.0;
const float CENTRE = 32.0;
const float HALF_WIDTH = 24.0;
const float FRONT_CORNER = 68.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 texel = floor(UV * size);
	float side = abs(texel.x + 0.5 - CENTRE);
	bool pillar = side < HALF_WIDTH && texel.y < FRONT_CORNER - floor(side * 0.5);
	vec2 uv = pillar ? UV - vec2(0.0, sink * TEXTURE_PIXEL_SIZE.y) : UV;
	vec4 color = SHARP_TEXTURE(TEXTURE, uv, size);
	COLOR = uv.y < 0.0 ? vec4(0.0) : tint * color;
}
