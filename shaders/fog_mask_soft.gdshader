shader_type canvas_item;

// 探索遮罩：R=当前房间，G=走廊/门洞，A=基础暗度。
// 当前房间整体显现；走廊则让圆形光照随玩家移动，不受走廊程序分段限制。

uniform vec4 mask_color : source_color = vec4(0.035, 0.042, 0.058, 1.0);
uniform vec2 map_cells = vec2(1.0, 1.0);
uniform vec2 light_center = vec2(0.0, 0.0);
uniform float light_radius = 11.0;
uniform float light_soft = 6.0;

void fragment() {
	vec2 t = TEXTURE_PIXEL_SIZE;
	vec4 c = texture(TEXTURE, UV) * 4.0;
	c += (texture(TEXTURE, UV + vec2(t.x, 0.0)) + texture(TEXTURE, UV - vec2(t.x, 0.0))
		+ texture(TEXTURE, UV + vec2(0.0, t.y)) + texture(TEXTURE, UV - vec2(0.0, t.y))) * 2.0;
	c += texture(TEXTURE, UV + t);
	c += texture(TEXTURE, UV - t);
	c += texture(TEXTURE, UV + vec2(t.x, -t.y));
	c += texture(TEXTURE, UV + vec2(-t.x, t.y));
	c += (texture(TEXTURE, UV + vec2(2.0 * t.x, 0.0)) + texture(TEXTURE, UV - vec2(2.0 * t.x, 0.0))
		+ texture(TEXTURE, UV + vec2(0.0, 2.0 * t.y)) + texture(TEXTURE, UV - vec2(0.0, 2.0 * t.y))) * 0.8;
	c /= 19.2;

	float current_room = smoothstep(0.25, 0.75, c.r);
	float corridor = smoothstep(0.25, 0.75, c.g);
	vec2 p = UV * map_cells;
	float lit = 1.0 - smoothstep(light_radius, light_radius + light_soft, distance(p, light_center));
	lit = max(current_room, lit * corridor);
	COLOR = vec4(mask_color.rgb, c.a * (1.0 - lit));
}
