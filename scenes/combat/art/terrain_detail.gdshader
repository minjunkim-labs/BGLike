shader_type canvas_item;

#include "res://scenes/combat/art/pixel_art.gdshaderinc"

uniform sampler2D detail_texture : source_color, filter_nearest, repeat_disable;
// 물 칸의 잔물결과 반짝임(#1048). 아틀라스의 water_column 열부터가 물이고, surface_top은 윗면 마름모가 시작하는 텍셀 줄이다.
// 텍셀 하나를 통째로 다른 마스터 팔레트 색으로 바꾸므로 도트 격자를 벗어나지 않는다.
uniform float water_column = 24.0;
uniform float surface_top = 0.0;
uniform vec4 water_dark : source_color = vec4(0.0666667, 0.2235294, 0.254902, 1.0);
uniform vec4 water_base : source_color = vec4(0.0901961, 0.2666667, 0.2901961, 1.0);
uniform vec4 water_light : source_color = vec4(0.1254902, 0.3137255, 0.3254902, 1.0);
uniform vec4 water_glint : source_color = vec4(0.282353, 0.501961, 0.517647, 1.0);

const vec2 TILE = vec2(64.0, 32.0);
// 물결 하나가 차지하는 텍셀 구역. 구역마다 나타나는 때와 자리가 다르다.
const vec2 RIPPLE = vec2(20.0, 6.0);
// 초당 그림 수와 물결 하나의 주기(그림 수). 유닛 대기 동작보다 느리게 바뀐다.
const float STEPS_PER_SECOND = 5.0;
const float RIPPLE_STEPS = 24.0;

varying vec4 tint;
// 타일 그림의 텍셀 좌표에 더하면 맵 전체에서 이어지는 텍셀 좌표가 된다. 물결이 칸 경계를 넘고 칸마다 되풀이되지 않는다.
varying flat vec2 map_offset;

void vertex() {
	tint = COLOR;
	vec2 origin = MODEL_MATRIX[3].xy / length(MODEL_MATRIX[0].xy);
	map_offset = floor((VERTEX + origin) * 2.0 - UV * vec2(textureSize(detail_texture, 0)) + 0.5);
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec4 ripple(vec4 still, vec2 texel) {
	float step_index = floor(TIME * STEPS_PER_SECOND);
	// 원본의 회색 점은 멈춘 잡티처럼 보이므로 점마다 다른 때에 켜고 끈다.
	if (still.r > still.g * 0.7) {
		still = fract(hash(texel) + floor(step_index / 3.0) / 6.0) < 0.34 ? water_glint : water_base;
	}
	float row = floor(texel.y / RIPPLE.y);
	vec2 shifted = vec2(texel.x + floor(hash(vec2(row, 7.0)) * RIPPLE.x), texel.y);
	vec2 block = floor(shifted / RIPPLE);
	float age = mod(step_index + floor(hash(block) * RIPPLE_STEPS), RIPPLE_STEPS);
	float life = floor((step_index + floor(hash(block) * RIPPLE_STEPS)) / RIPPLE_STEPS);
	float seed = hash(block + life * 17.0);
	// 짧게 생겨 옆으로 퍼지고, 가운데가 끊기며 사라진다.
	float reach = age < 2.0 ? 1.0 : (age < 4.0 ? 3.0 : (age < 11.0 ? 5.0 : 0.0));
	vec2 local = shifted - block * RIPPLE - vec2(6.0 + floor(seed * 8.0), 1.0 + floor(fract(seed * 7.0) * 3.0));
	float side = abs(local.x);
	if (reach > 0.0 && side <= reach) {
		bool broken = age >= 8.0 && side < 3.0;
		if (local.y == 0.0 && !broken) {
			return side < reach - 1.0 && age >= 3.0 && age < 8.0 ? water_glint : water_light;
		}
		if (local.y == 1.0 && !broken && side < reach) {
			return water_dark;
		}
	}
	return still;
}

// 물 칸의 텍셀 가운데 좌표를 읽어 물결을 입힌 색. 윗면 마름모 밖(옆면·투명)은 그대로다.
vec4 water(vec2 texel) {
	vec4 still = texture(detail_texture, texel / vec2(textureSize(detail_texture, 0)));
	vec2 inside = abs(vec2(mod(texel.x, TILE.x), texel.y - surface_top) / TILE - 0.5);
	return inside.x + inside.y < 0.5 && still.a > 0.0 ? ripple(still, floor(texel) + map_offset) : still;
}

void fragment() {
	vec2 pixel = UV * vec2(textureSize(detail_texture, 0));
	vec4 color = SHARP_TEXTURE(detail_texture, UV, vec2(textureSize(detail_texture, 0)));
	// fwidth를 쓰는 값은 분기 밖에서 구한다.
	vec2 weight = sharp_weight(pixel);
	bool magnified = sharp_magnified(pixel);
	if (pixel.x >= water_column * TILE.x) {
		// SHARP_TEXTURE와 같은 식이다. 물결을 텍셀마다 먼저 입힌 뒤 섞어야 1080p에서도 물결의 도트 크기가 고르다.
		vec2 seam = floor(pixel + 0.5);
		color = magnified ? sharp_mix(water(seam + vec2(-0.5, -0.5)), water(seam + vec2(0.5, -0.5)),
			water(seam + vec2(-0.5, 0.5)), water(seam + vec2(0.5, 0.5)), weight) : water(floor(pixel) + 0.5);
	}
	COLOR = tint * color;
}
