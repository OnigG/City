shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 p = UV * vec2(768.0,512.0);
	vec2 grid = mod(p+16.0,32.0);
	float lines = max(1.0-step(0.9,grid.x),1.0-step(0.9,grid.y));
	float crosses = max((1.0-step(1.2,grid.x))*step(abs(grid.y-16.0),2.5),
	                    (1.0-step(1.2,grid.y))*step(abs(grid.x-16.0),2.5));
	float glow = max(0.0,1.0-length((UV-vec2(0.48,0.40))*1.4));
	vec3 field = mix(vec3(0.115,0.21,0.22),vec3(0.25,0.39,0.365),glow);
	COLOR = vec4(field+vec3(0.024)*lines+vec3(0.038)*crosses,1.0);
}
