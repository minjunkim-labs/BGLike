shader_type canvas_item;

#include "res://scenes/combat/art/pixel_art.gdshaderinc"

// 아직 일어나지 않은 결과의 그림에서 색만 뺀다. 밝기는 그대로라 모양과 숫자는 읽힌다.

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 color = tint * SHARP_TEXTURE(TEXTURE, UV, 1.0 / TEXTURE_PIXEL_SIZE);
	COLOR = vec4(vec3(dot(color.rgb, vec3(0.2126, 0.7152, 0.0722))), color.a);
}
