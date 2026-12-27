extends RefCounted
# One worn impression for the suit and the capsule. Same paths as
# extras/jubilee/jubilee-stamp.svg (the art folder isn't shipped).
const ARM := """
	<g transform="rotate(-9 300 548)">
	  <path transform="translate(48 24) scale(0.96 0.95)" d="M202 480L196 435 178 372V314L193 299H224V353L238 360V278L252 264H284V346L298 339V256L313 241H346V322L360 316V268H391L408 285V320H368L252 370 277 395 319 385 292 427 344 390 365 352H403V405L333 454V480Z"/>
	  <path d="M194 500H352V585H194Z M218 528H246V556H218Z"/>
	  <path d="M218 605H346L375 932 210 848Z"/>
	</g>
	<path d="M324 515L344 495H388L405 512V554L388 571H344L324 551Z M354 518V548H384V518Z"/>
	<path d="M378 518H446V548H378Z"/>
	<path d="M427 510L446 491H492L474 515H457L451 521V545L457 551H468L488 575H446L427 556Z"/>
"""
static var _ink: ImageTexture

static func stamp() -> ImageTexture:
	if _ink:
		return _ink
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 1024 1024">' + \
		'<g fill="#505761" fill-rule="evenodd"><circle cx="512" cy="512" r="421" fill="none" stroke="#505761" stroke-width="54"/>' + \
		ARM + '<g transform="translate(1024 0) scale(-1 1)">' + ARM + '</g>' + \
		'<path d="M489 403H535L512 475Z M489 663H535L512 593Z"/></g></svg>'
	var im := Image.new()
	if im.load_svg_from_string(svg) != OK:
		push_error("Could not draw the Jubilee stencil")
		return null
	var pixels := im.get_data()
	var tooth := preload("res://scripts/tex.gd")._layer_n(743, 0.19, 3, im.get_width())
	for i in tooth.size():
		var a := i * 4 + 3
		if pixels[a]:
			pixels[a] = int(pixels[a] * smoothstep(41.0, 151.0, tooth[i]))
	im.set_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, pixels)
	im.fix_alpha_edges()
	im.generate_mipmaps()
	_ink = ImageTexture.create_from_image(im)
	return _ink
