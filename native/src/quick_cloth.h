#pragma once

#include <godot_cpp/classes/ref_counted.hpp>

namespace godot {

// The math of combat/swift_cloth.gd, swift_drape.gd and swift_cloth_renderer.gd, compiled. Each method does what
// the script of the same place does, step by step, so change both together. Scalars are double and vectors float,
// as in GDScript, or the results drift apart.
class QuickCloth : public RefCounted {
	GDCLASS(QuickCloth, RefCounted)

protected:
	static void _bind_methods();

public:
	// Changed whenever the arguments change, so that an old library is not used with new scripts.
	static int64_t version();
	static Array hang(const Array &p_sheet, const Array &p_limbs, const PackedFloat64Array &p_settings, const Vector2 &p_push);
	static Array lay_edge(const Array &p_edge, const PackedVector2Array &p_placed, const Array &p_joints, const Array &p_ground, const PackedFloat64Array &p_settings);
	static Array outline(const PackedInt32Array &p_places, const PackedVector2Array &p_shares, int64_t p_columns, const PackedVector2Array &p_grid, int64_t p_smoothing, double p_feather);
};

} // namespace godot
