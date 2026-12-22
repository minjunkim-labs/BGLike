shader_type canvas_item;

#include "res://scenes/combat/art/pixel_art.gdshaderinc"

// 갈라진 대지가 열리고 닫히는 동안 구멍 그림(CombatGroundArt.fissure_image)을 균열에서부터 드러낸다.
// order의 r은 텍셀이 열리는 차례(0 먼저, 1 마지막), g는 윗면 마름모 안이면 1이다. progress가 1이면 구멍 그림과 같다.
uniform sampler2D order : filter_nearest, repeat_disable;
uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform vec4 hot : source_color = vec4(1.0);
uniform vec4 glow : source_color = vec4(1.0);

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 color = SHARP_TEXTURE(TEXTURE, UV, 1.0 / TEXTURE_PIXEL_SIZE);
	vec2 texel = (floor(UV / TEXTURE_PIXEL_SIZE) + 0.5) * TEXTURE_PIXEL_SIZE;
	vec2 down = vec2(0.0, TEXTURE_PIXEL_SIZE.y);
	vec4 here = texture(order, texel);
	float above = texture(order, max(texel - down, TEXTURE_PIXEL_SIZE * 0.5)).r;
	float top = step(0.5, here.g);
	float open = step(here.r, progress);
	float hole = top * step(0.95, color.a);
	// 좁은 균열은 빛으로 차 있고, 벌어지면서 속부터 어두워진다.
	float heat = clamp(1.0 - (progress - here.r) * 2.0 - progress * 1.1, 0.0, 1.0);
	color.rgb = mix(color.rgb, mix(glow.rgb, hot.rgb, step(0.62, heat)), hole * floor(heat * 4.0 + 0.5) / 4.0);
	// 움직이는 뒤쪽 가장자리의 금빛 테두리와 앞쪽 가장자리의 밝은 선.
	color.rgb = mix(color.rgb, hot.rgb, hole * step(progress, above - 0.0001));
	float lip = top * (1.0 - open) * step(above, progress);
	COLOR = tint * mix(vec4(color.rgb, color.a * open), vec4(glow.rgb, 0.6), lip);
}
