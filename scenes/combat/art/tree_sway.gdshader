shader_type canvas_item;

#include "res://scenes/combat/art/pixel_art.gdshaderinc"

// 나무가 느리게 흔들린다(#1048). 그림의 가로줄을 텍셀 단위로 옮기므로 도트가 뭉개지지 않는다. 밑동은 움직이지 않는다.
// 꼭대기가 좌우로 움직이는 최대 텍셀 수와 한 번 오가는 시간(초).
uniform float reach = 2.0;
uniform float period = 5.0;

// 이 줄부터 아래(밑동·뿌리)는 멈춰 있다. 나무 그림의 불투명 영역은 12~87번째 줄이다.
const float ROOT_ROW = 70.0;
const float TOP_ROW = 12.0;
const float STEPS_PER_SECOND = 6.0;

varying vec4 tint;
varying flat float phase;

void vertex() {
	tint = COLOR;
	// 나무마다 다른 때에 흔들린다. 바람이 왼쪽에서 오른쪽으로 지나가듯 위치 순서로 어긋난다.
	phase = dot(MODEL_MATRIX[3].xy / length(MODEL_MATRIX[0].xy), vec2(0.031, 0.047));
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	float row = floor(UV.y * size.y);
	float height = clamp((ROOT_ROW - row) / (ROOT_ROW - TOP_ROW), 0.0, 1.0);
	float time = floor(TIME * STEPS_PER_SECOND) / STEPS_PER_SECOND;
	// 긴 흔들림에 짧은 흔들림을 조금 섞어 시계추처럼 보이지 않게 한다. 위쪽이 조금 늦게 따라온다.
	float angle = time * TAU / period - phase - height * 0.8;
	float sway = 0.75 * sin(angle) + 0.25 * sin(angle * 2.3 + 1.0);
	vec2 uv = UV - vec2(floor(reach * height * sway + 0.5) * TEXTURE_PIXEL_SIZE.x, 0.0);
	COLOR = tint * SHARP_TEXTURE(TEXTURE, uv, size);
}
