shader_type canvas_item;
// 화면 가장자리를 바깥 색으로 살짝 어둡게 한다(#961). 맵 위·HUD 아래의 화면 전체 사각형에 쓴다.

uniform vec4 shade : source_color = vec4(0.050980393, 0.05882353, 0.078431375, 1.0);
// 화면 가운데에서 모서리까지를 1.414로 본 거리. 이 안쪽은 그대로 둔다.
uniform float inner = 0.6;
// 모서리의 불투명도.
uniform float strength = 0.55;

void fragment() {
	float edge = smoothstep(inner, 1.414, length((SCREEN_UV - 0.5) * 2.0));
	COLOR = vec4(shade.rgb, edge * strength);
}
