#pragma once

#include <godot_cpp/classes/node2d.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <memory>

namespace godot {

struct Motion;

// The animation of one fighter, compiled: the layers of the addon and of this game that move the bones, and what
// keeps the body out of the ground. Each part does what the script of the same name does, step by step, so change
// both together. turning/quick_animator.gd feeds it. Scalars are double and vectors float, as in GDScript, or the
// results drift apart.
class QuickMotion : public RefCounted {
	GDCLASS(QuickMotion, RefCounted)

	std::unique_ptr<Motion> motion;

protected:
	static void _bind_methods();

public:
	QuickMotion();
	~QuickMotion();

	// Changed whenever the arguments change, so that an old library is not used with new scripts.
	static int64_t version();

	void set_up(const Array &p_bones, const Array &p_nodes, const Array &p_layers, const PackedInt32Array &p_kinds, double p_leg_length);
	void set_up_ground(Object *p_ground, Object *p_appendages, int64_t p_mask);
	void forget(bool p_only_chains);
	void set_clip(bool p_is_there, const PackedFloat64Array &p_facts);
	void set_drawing(bool p_is_there, const PackedFloat32Array &p_times, const Array &p_values, const Array &p_slopes, const Array &p_steps);
	void set_weapon(bool p_is_there, bool p_has_holds, const PackedFloat64Array &p_facts);
	void set_shield(bool p_is_there, bool p_has_holds, const PackedFloat64Array &p_facts);
	void set_ground(const PackedFloat32Array &p_heights, const PackedFloat32Array &p_edges, const PackedByteArray &p_breaks, const PackedFloat64Array &p_facts);
	void set_room_ahead(double p_room);
	void begin(const PackedFloat64Array &p_facts, const Transform2D &p_rig_to_world, const PackedFloat32Array &p_frame, const Callable &p_probe);
	void apply(int64_t p_from, int64_t p_to);
	void turn(const StringName &p_bone, double p_amount);
	void shift(const StringName &p_bone, const Vector2 &p_amount);
	void spin();
	void rest_on_ground();
	void finish(int64_t p_from, int64_t p_to);
	Vector2 move_bones();
	PackedFloat64Array get_marks() const;
	double get_rotation_of(const StringName &p_bone);
	PackedFloat64Array save(const Array &p_feet);
	void load(const PackedFloat64Array &p_pose, const Array &p_feet);
};

} // namespace godot
