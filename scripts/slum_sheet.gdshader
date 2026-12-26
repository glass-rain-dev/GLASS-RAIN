shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Corrugated iron, a millimetre thick: the same sheet from either side.
#define SHEET
#include "slum_piece.gdshaderinc"
