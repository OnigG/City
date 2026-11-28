shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 clear_lot = vec4(-10.0);
varying vec2 lot_position;
void vertex() {
	lot_position = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}
void fragment() {
	if (all(greaterThanEqual(lot_position, clear_lot.xy)) && all(lessThan(lot_position, clear_lot.zw))) {
		discard;
	}
	ALBEDO = COLOR.rgb;
}
