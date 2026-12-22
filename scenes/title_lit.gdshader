shader_type canvas_item;
// 타이틀 밤 장면의 모닥불 빛. 원본 도트에 밤 색을 곱하고, 불 쪽 면과 가장자리만 따뜻하게 밝힌다.

#include "res://scenes/combat/art/pixel_art.gdshaderinc"

uniform vec3 night = vec3(0.46, 0.54, 0.80);
uniform vec3 warm = vec3(1.32, 1.10, 0.84);
uniform vec3 rim_color : source_color = vec3(1.0, 0.72, 0.34);
// 불에서 이 그림까지의 위치(텍셀). 땅은 그림의 왼쪽 위, 물체는 발밑 기준이다.
uniform vec2 from_fire = vec2(0.0);
uniform float reach = 120.0;
// 깜빡임. 1이 기본이다.
uniform float energy = 1.0;
// 땅은 픽셀마다 거리를 재고, 물체는 발밑 한 점의 거리와 불 쪽 면으로 칠한다.
uniform bool is_ground = false;
// 물체에서 불이 있는 쪽. -1 왼쪽, 1 오른쪽, 0 정면.
uniform float side = 0.0;
uniform float rim = 0.8;
// 물체가 받는 불빛의 세기.
uniform float strength = 1.0;

varying vec4 tint;

float falloff(vec2 offset) {
	float far = length(offset * vec2(1.0, 1.9)) / (reach * energy);
	return pow(clamp(1.0 - far, 0.0, 1.0), 1.25);
}

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec4 color = SHARP_TEXTURE(TEXTURE, UV, size);
	vec2 texel = floor(UV * size);
	float light;
	float edge = 0.0;
	if (is_ground) {
		// 도트 화풍에 맞게 빛을 계단으로 끊고, 계단 경계만 체크무늬로 섞는다.
		float check = mod(texel.x + texel.y, 2.0) * 0.5;
		light = floor(falloff(from_fire + texel) * 9.0 + check) / 9.0;
	} else {
		float across = clamp(0.5 + side * (UV.x - 0.5) * 1.7, 0.0, 1.0);
		light = strength * falloff(from_fire) * mix(0.48, 1.15, floor(across * 5.0 + 0.5) / 5.0);
		if (side != 0.0) {
			vec2 toward = vec2(side, 0.0) * TEXTURE_PIXEL_SIZE;
			float near = texture(TEXTURE, UV + toward).a * texture(TEXTURE, UV + toward * 2.0).a;
			edge = (1.0 - near) * step(0.12, dot(color.rgb, vec3(0.3333))) * rim * falloff(from_fire) * energy;
		}
	}
	color.rgb *= mix(night, warm, light);
	color.rgb = mix(color.rgb, rim_color, clamp(edge, 0.0, 1.0));
	COLOR = tint * color;
}
