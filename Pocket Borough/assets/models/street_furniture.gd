extends RefCounted
## Props are batched into the lot mesh so previews and built roads share geometry.
static func bus_sign(art) -> void:
	art.box(0.31,0.09,-0.45,0.035,0.57,0.035,Color("#425669"))
	art.box(0.24,0.53,-0.46,0.17,0.18,0.046,Color("#237399"))
	art.box(0.265,0.62,-0.412,0.12,0.048,0.009,Color("#eaf6eb"))
	art.box(0.275,0.56,-0.412,0.10,0.027,0.009,Color("#eaf6eb"))

static func junction(art, directions: Array[Vector2i]) -> void:
	for step: Vector2i in directions:
		# Stripes lie across each traffic approach.
		for i in range(-2,3):
			if step.x:
				art.box(step.x*0.36-0.053,0.059,i*0.096-0.023,0.106,0.009,0.046,Color("#ede9cc"))
			else:
				art.box(i*0.096-0.023,0.059,step.y*0.36-0.053,0.046,0.009,0.106,Color("#ede9cc"))
	art.box(0.36,0.035,0.36,0.032,0.54,0.032,Color("#5b6e78"))
	art.box(0.23,0.57,0.36,0.16,0.03,0.032,Color("#5b6e78"))
	art.box(0.21,0.54,0.34,0.10,0.04,0.067,Color("#ffe6ab"))
