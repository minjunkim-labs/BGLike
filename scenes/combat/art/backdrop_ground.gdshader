shader_type canvas_item;
// 맵 바깥 바닥(#1102). 맵 바로 옆은 그림자로 어둡고, 멀어질수록 바깥 색으로 사라진다.

#include "res://scenes/combat/art/pixel_art.gdshaderinc"
#include "res://scenes/combat/art/backdrop_shade.gdshaderinc"

uniform sampler2D detail_texture : source_color, filter_nearest, repeat_disable;
// 맵 마름모의 가운데와 반 크기(전투 좌표).
uniform vec2 center;
uniform vec2 half_size = vec2(1.0);
uniform float fade_start = 0.35;
uniform float fade_end = 1.4;

// 맵 끝에 닿은 그림자의 진하기와 너비.
const float CONTACT = 0.45;
const float CONTACT_WIDTH = 0.1;

varying vec2 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 color = SHARP_TEXTURE(detail_texture, UV, vec2(textureSize(detail_texture, 0)));
	vec2 offset = abs(spot - center) / half_size;
	float away = offset.x + offset.y - 1.0;
	color.rgb *= 1.0 - CONTACT * (1.0 - smoothstep(0.0, CONTACT_WIDTH, away));
	COLOR = vec4(backdrop_color(color.rgb, 1.0 - smoothstep(fade_start, fade_end, away)), color.a);
}
