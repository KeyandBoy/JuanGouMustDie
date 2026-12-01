shader_type canvas_item;
// 第二层「认知污染」全屏降饱和（设计 §4.3）：
// saturation 1.0→0.0 由污染决定（第一层/第三层不显示该层，saturation 恒 1）。
// 采样屏幕纹理，只改颜色不改几何；HUD 在更高 CanvasLayer，不会被染。

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform float saturation : hint_range(0.0, 1.0) = 1.0;
// 高污染时叠一点紫色调，避免纯灰看着像显示器坏了
uniform float tint_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint_color : source_color = vec3(0.55, 0.42, 0.70);

void fragment() {
	vec3 src = texture(screen_tex, SCREEN_UV).rgb;
	float lum = dot(src, vec3(0.2126, 0.7152, 0.0722));
	vec3 col = mix(vec3(lum), src, clamp(saturation, 0.0, 1.0));
	col = mix(col, tint_color, clamp(tint_amount, 0.0, 1.0) * 0.14);
	COLOR = vec4(col, 1.0);
}
