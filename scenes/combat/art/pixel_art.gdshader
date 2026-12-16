shader_type canvas_item;

#include "res://scenes/combat/art/pixel_art.gdshaderinc"

// 어두운 바닥 위 아군 그림을 밝힐 수 있다(이슈 1003). 0이면 원본 색 그대로다. 아군 재질도 지금은 0이다(#1014).
// 밝기(luma)가 낮을수록 더 크게 곱한다. 채도는 대체로 유지된다(1을 넘는 채널은 잘린다). 검은 외곽선은 여전히 어둡다.
uniform float lift : hint_range(0.0, 1.0) = 0.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 color = SHARP_TEXTURE(TEXTURE, UV, 1.0 / TEXTURE_PIXEL_SIZE);
	float luma = dot(color.rgb, vec3(0.2126, 0.7152, 0.0722));
	color.rgb = min(color.rgb * (1.0 + lift * (1.0 - luma)), vec3(1.0));
	COLOR = tint * color;
}
