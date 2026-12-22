// 맵 바깥 풍경(#1102)의 색. 채도를 낮추고 막의 어둡기를 곱한 뒤, 진하기(strength)만큼만 바깥 색 위에 남긴다.
uniform vec4 shade : source_color = vec4(1.0);
uniform vec4 outer : source_color = vec4(0.050980393, 0.05882353, 0.078431375, 1.0);

const float GREY = 0.25;

vec3 backdrop_color(vec3 color, float strength) {
	float light = dot(color, vec3(0.3, 0.59, 0.11));
	return mix(outer.rgb, mix(color, vec3(light), GREY) * shade.rgb, strength);
}
