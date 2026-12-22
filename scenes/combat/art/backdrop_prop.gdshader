shader_type canvas_item;
// 맵 바깥 소품(#1102). 정점 색의 알파는 투명도가 아니라 진하기다. 뒤의 바닥이 비치지 않고 바깥 색으로 어두워진다.

#include "res://scenes/combat/art/pixel_art.gdshaderinc"
#include "res://scenes/combat/art/backdrop_shade.gdshaderinc"

varying float strength;

void vertex() {
	strength = COLOR.a;
}

void fragment() {
	vec4 color = SHARP_TEXTURE(TEXTURE, UV, vec2(textureSize(TEXTURE, 0)));
	COLOR = vec4(backdrop_color(color.rgb, strength), color.a);
}
