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

// 그림의 가로줄 row가 옆으로 옮겨 갈 텍셀 수.
float sway(float row, float start) {
	float height = clamp((ROOT_ROW - row) / (ROOT_ROW - TOP_ROW), 0.0, 1.0);
	float time = floor(TIME * STEPS_PER_SECOND) / STEPS_PER_SECOND;
	// 긴 흔들림에 짧은 흔들림을 조금 섞어 시계추처럼 보이지 않게 한다. 위쪽이 조금 늦게 따라온다.
	float angle = time * TAU / period - start - height * 0.8;
	return floor(reach * height * (0.75 * sin(angle) + 0.25 * sin(angle * 2.3 + 1.0)) + 0.5);
}

// 텍셀 가운데 좌표의 색을 그 줄이 옮겨 간 만큼 되짚어 읽는다. 내장 TEXTURE는 함수 인자로 넘길 수 없어 매크로다.
#define SWAYED(texel) texture(TEXTURE, ((texel) - vec2(sway(floor((texel).y), phase), 0.0)) * TEXTURE_PIXEL_SIZE)

void fragment() {
	// SHARP_TEXTURE와 같은 식이다. 줄을 먼저 옮긴 텍셀 넷을 섞어야 1080p에서도 줄 경계의 도트가 고르다.
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	vec2 seam = floor(pixel + 0.5);
	COLOR = tint * mix(SWAYED(floor(pixel) + 0.5), sharp_mix(SWAYED(seam + vec2(-0.5, -0.5)),
		SWAYED(seam + vec2(0.5, -0.5)), SWAYED(seam + vec2(-0.5, 0.5)), SWAYED(seam + vec2(0.5, 0.5)),
		sharp_weight(pixel)), float(sharp_magnified(pixel)));
}
