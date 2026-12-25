#include "quick_cloth.h"

#include <cmath>
#include <godot_cpp/classes/geometry2d.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <vector>

using namespace godot;

namespace {

// As in VerletCloth and its Capsule.
constexpr double SLOPE_ABOVE = 1.4;
constexpr double SLOPE_BELOW = 0.2;
constexpr double ROW_SQUEEZE = 0.4;
constexpr double ROW_STRETCH = 1.5;
constexpr double LEAST_SQUARE = ROW_SQUEEZE * ROW_SQUEEZE;
constexpr double MOST_SQUARE = ROW_STRETCH * ROW_STRETCH;
constexpr double ROW_STRENGTH = 0.4;
constexpr double ROW_EVENNESS = 0.15;
constexpr int PASSES = 2;
const double STEEP_ABOVE = std::sqrt(1.0 + SLOPE_ABOVE * SLOPE_ABOVE);
const double STEEP_BELOW = std::sqrt(1.0 + SLOPE_BELOW * SLOPE_BELOW);

constexpr double DEGREE = Math_PI / 180.0;
// As in GarmentDrape.
constexpr double KNEE_LIFT = DEGREE * 150.0;
constexpr double SHIN_LIFT_AHEAD = DEGREE * 42.0;
constexpr double SHIN_LIFT_BEHIND = DEGREE * 64.0;
constexpr double LIFT_SOFTNESS = DEGREE * 16.0;
constexpr double BEHIND = DEGREE * 100.0;
constexpr double PASSED = 1.4;
constexpr double TOP_RATE = 3.4;
constexpr double HEM_RATE = 1.7;
constexpr double SWING_DAMPING = 0.42;
constexpr double FASTEST_SEND = 2.0;
constexpr double FLUTTER = DEGREE * 4.5;
constexpr double FLUTTER_RATE = 8.5;
// As in SoftBrush.
constexpr double MAX_MITER = 2.0;

inline double least(double a, double b) { return a < b ? a : b; }
inline double most(double a, double b) { return a > b ? a : b; }
inline double within(double value, double low, double high) { return value < low ? low : (value > high ? high : value); }
inline double mix(double from, double to, double share) { return from + (to - from) * share; }
inline Vector2 times(const Vector2 &v, double by) { return v * (real_t)by; }
inline Vector2 between(const Vector2 &from, const Vector2 &to, double share) { return from.lerp(to, (real_t)share); }

inline double step_smoothly(double from, double to, double value) {
	const double share = within((value - from) / (to - from), 0.0, 1.0);
	return share * share * (3.0 - 2.0 * share);
}

// How far to one side the rounded end of a limb and its slopes reach at a height.
inline double reach_of(const Vector2 &end, double height, double side, double radius) {
	const double away = std::fabs(height - end.y);
	if (height > end.y) {
		if (away * STEEP_BELOW < radius * SLOPE_BELOW) {
			return end.x * side + std::sqrt(radius * radius - away * away);
		}
		return end.x * side + radius * STEEP_BELOW - away * SLOPE_BELOW;
	}
	if (away * STEEP_ABOVE < radius * SLOPE_ABOVE) {
		return end.x * side + std::sqrt(radius * radius - away * away);
	}
	return end.x * side + radius * STEEP_ABOVE - away * SLOPE_ABOVE;
}

} // namespace

int64_t QuickCloth::version() { return 1; }

Array QuickCloth::hang(const Array &p_sheet, const Array &p_limbs, const PackedFloat64Array &p_settings, const Vector2 &p_push) {
	PackedVector2Array points = p_sheet[0];
	PackedVector2Array velocities = p_sheet[1];
	const PackedVector2Array targets = p_sheet[2];
	const PackedVector2Array last_targets = p_sheet[3];
	const PackedFloat32Array segment_lengths = p_sheet[4];
	const PackedFloat32Array span_squares = p_sheet[5];
	const PackedFloat32Array row_gaps = p_sheet[6];
	const PackedFloat32Array floor_heights = p_sheet[7];
	const PackedVector2Array limb_starts = p_limbs[0];
	const PackedVector2Array limb_ends = p_limbs[1];
	const PackedVector2Array limb_last_starts = p_limbs[2];
	const PackedVector2Array limb_last_ends = p_limbs[3];
	const PackedFloat64Array limb_radii = p_limbs[4];
	const PackedInt32Array held_limbs = p_limbs[5];
	const PackedInt32Array held_columns = p_limbs[6];
	const PackedInt32Array held_sides = p_limbs[7];
	const int steps = (int)p_settings[0];
	const double delta = p_settings[1];
	const int wide = (int)p_settings[2];
	const int pinned = (int)p_settings[3];
	const double keep = p_settings[4];
	const double spring = p_settings[5];
	const double straightness = p_settings[6];
	const bool glides = p_settings[7] != 0.0;
	const double closest = straightness * straightness;
	const int size = points.size();
	ERR_FAIL_COND_V(wide < 1 || pinned < wide || pinned > size || size % wide != 0, Array());
	ERR_FAIL_COND_V(velocities.size() != size || targets.size() != size || last_targets.size() != size, Array());
	ERR_FAIL_COND_V(segment_lengths.size() != size || span_squares.size() != size || row_gaps.size() != size, Array());

	Vector2 *at = points.ptrw();
	Vector2 *speeds = velocities.ptrw();
	const Vector2 *target = targets.ptr();
	const Vector2 *last = last_targets.ptr();
	const float *lengths = segment_lengths.ptr();
	const float *spans = span_squares.ptr();
	const float *gaps = row_gaps.ptr();
	const float *floors = floor_heights.ptr();
	const bool has_floors = floor_heights.size() == size;
	const int held = held_limbs.size();
	const Transform2D slowed = Transform2D(Vector2(keep, 0.0), Vector2(0.0, keep), p_push);
	const bool has_hangs = pinned == wide && size > wide;
	std::vector<Vector2> hangs(has_hangs ? wide : 0);
	std::vector<Vector2> before(size);

	for (int index = 0; index < steps; index++) {
		const double share = double(index + 1) / steps;
		for (int spot = 0; spot < size; spot++) {
			before[spot] = at[spot];
			speeds[spot] = slowed.xform(speeds[spot]);
		}
		for (int spot = 0; spot < pinned; spot++) {
			at[spot] = between(last[spot], target[spot], share);
		}
		for (int spot = pinned; spot < size; spot++) {
			const Vector2 here = at[spot];
			const Vector2 goal = between(last[spot], target[spot], share);
			at[spot] = here + times(speeds[spot] + times(goal - here, spring), delta);
		}
		if (has_hangs) {
			for (int column = 0; column < wide; column++) {
				const Vector2 upper = between(last[column], target[column], share);
				const int lower = column + wide;
				hangs[column] = upper - (between(last[lower], target[lower], share) - upper);
			}
		}

		for (int pass = 0; pass < PASSES; pass++) {
			// Neighboring columns.
			for (int start = pinned; start < size; start += wide) {
				Vector2 left;
				Vector2 here = at[start];
				for (int spot = start; spot < start + wide - 1; spot++) {
					Vector2 right = at[spot + 1];
					double rest = gaps[spot];
					if (rest > 0.0) {
						Vector2 apart = right - here;
						const double square = apart.length_squared();
						rest *= rest;
						if (square < rest * LEAST_SQUARE || square > rest * MOST_SQUARE) {
							rest = gaps[spot];
							const double distance = most(apart.length(), 0.0001);
							const double wanted = within(distance, rest * ROW_SQUEEZE, rest * ROW_STRETCH);
							apart = times(apart, (distance - wanted) / distance * ROW_STRENGTH * 0.5);
							here += apart;
							right -= apart;
						}
						if (spot > start) {
							Vector2 uneven = times(times(left + right, 0.5) - here, ROW_EVENNESS);
							here += uneven;
							uneven = times(uneven, 0.5);
							at[spot - 1] = left - uneven;
							right -= uneven;
						}
					}
					at[spot] = here;
					left = here;
					here = right;
				}
				at[start + wide - 1] = here;
			}

			// Lengths and bends.
			for (int column = 0; column < wide; column++) {
				Vector2 above = at[pinned - wide + column];
				Vector2 top = at[(pinned > 2 * wide ? pinned - 2 * wide : 0) + column];
				double above_share = 0.0;
				double top_share = 0.0;
				for (int spot = pinned + column; spot < size; spot += wide) {
					Vector2 here = at[spot];
					const double length = lengths[spot];
					Vector2 fix = here - above;
					fix = times(fix, length / (fix.length() + 0.000001) - 1.0);
					here += times(fix, 1.0 - above_share);
					above -= times(fix, above_share);
					double span = spans[spot];
					if (span > 0.0) {
						const double apart = top.distance_squared_to(here);
						if (apart < span * closest || apart > span) {
							const double distance = most(std::sqrt(apart), 0.0001);
							span = std::sqrt(span);
							fix = here - top;
							fix = times(fix, within(distance, span * straightness, span) / distance - 1.0);
							here += times(fix, 1.0 - top_share);
							if (top_share > 0.0) {
								at[spot - 2 * wide] = top - times(fix, top_share);
							}
						}
					} else if (has_hangs) {
						const Vector2 from_top = here - hangs[column];
						const double nearest = 2.0 * length * straightness;
						if (from_top.length() < nearest) {
							here += times(from_top.normalized(), nearest - from_top.length());
						}
					}
					at[spot - wide] = above;
					top = above;
					above = here;
					top_share = above_share;
					above_share = 0.5;
				}
				at[size - wide + column] = above;
			}

			// Limbs.
			int placed = -1;
			Vector2 from;
			Vector2 to;
			Vector2 normal;
			double radius = 0.0;
			double clear_right = 0.0;
			double clear_left = 0.0;
			for (int hold = 0; hold < held; hold++) {
				const int side = held_sides[hold];
				if (held_limbs[hold] != placed) {
					placed = held_limbs[hold];
					from = glides ? between(limb_last_starts[placed], limb_starts[placed], share) : limb_starts[placed];
					to = glides ? between(limb_last_ends[placed], limb_ends[placed], share) : limb_ends[placed];
					radius = limb_radii[placed];
					clear_right = most(from.x, to.x) + radius * STEEP_ABOVE;
					clear_left = least(from.x, to.x) - radius * STEEP_ABOVE;
					normal = (to - from).orthogonal().normalized();
					if (normal.x < 0.0) {
						normal = -normal;
					}
				}
				const double rise = double(to.y) - double(from.y);
				for (int spot = wide + held_columns[hold]; spot < size; spot += wide) {
					const Vector2 here = at[spot];
					if (side > 0 ? here.x > clear_right : here.x < clear_left) {
						continue;
					}
					const double height = here.y;
					double reach = most(reach_of(from, height, side, radius), reach_of(to, height, side, radius));
					if (std::fabs(rise) > 0.001) {
						const Vector2 out = times(normal, side);
						const double along = (height - from.y - out.y * radius) / rise;
						if (along > 0.0 && along < 1.0) {
							const double edge = mix(from.x, to.x, along) + out.x * radius;
							reach = most(reach, edge * side);
						}
					}
					const double push = most(reach - double(here.x) * side, 0.0) * side;
					if (push != 0.0) {
						at[spot].x = here.x + push;
						before[spot].x = before[spot].x + push;
					}
				}
			}

			if (has_floors) {
				for (int spot = pinned > wide ? pinned : wide; spot < size; spot++) {
					const double depth = double(at[spot].y) - floors[spot];
					if (depth > 0.0) {
						at[spot].y = floors[spot];
						before[spot].y = before[spot].y - depth;
					}
				}
			}
		}
		for (int spot = pinned; spot < size; spot++) {
			speeds[spot] = (at[spot] - before[spot]) / (real_t)delta;
		}
	}
	Array done;
	done.append(points);
	done.append(velocities);
	return done;
}

Array QuickCloth::lay_edge(const Array &p_edge, const PackedVector2Array &p_placed, const Array &p_joints, const Array &p_ground, const PackedFloat64Array &p_settings) {
	const PackedFloat32Array edge_angles = p_edge[0];
	const PackedFloat32Array edge_lengths = p_edge[1];
	PackedFloat32Array edge_swings = p_edge[2];
	PackedFloat32Array edge_speeds = p_edge[3];
	PackedVector2Array edge_line = p_edge[4];
	const PackedFloat32Array down_angles = p_edge[5];
	const PackedVector2Array joint_places = p_joints[0];
	const PackedFloat64Array joint_radii = p_joints[1];
	const PackedFloat64Array joint_reaches = p_joints[2];
	const PackedByteArray joint_thighs = p_joints[3];
	const PackedFloat32Array heights = p_ground[0];
	const PackedFloat32Array edges = p_ground[1];
	const PackedByteArray breaks = p_ground[2];
	const double delta = p_settings[0];
	const double side = p_settings[1];
	const int column = (int)p_settings[2];
	const int columns = (int)p_settings[3];
	const int rows = (int)p_settings[4];
	const int loose = (int)p_settings[5];
	const int fitted = (int)p_settings[6];
	const double push = p_settings[7];
	const double clock = p_settings[8];
	const double flutter = p_settings[9];
	const double own_rate = p_settings[10];
	const double max_bend = p_settings[11];
	const bool is_level = p_settings[12] != 0.0;
	const double ground_reach = p_settings[13];
	const bool has_ground = heights.size() > 1;
	ERR_FAIL_COND_V(loose < 1 || loose > rows || p_placed.size() < rows * columns || column >= columns, Array());
	ERR_FAIL_COND_V(edge_angles.size() < rows || edge_lengths.size() < rows || edge_swings.size() < rows, Array());
	ERR_FAIL_COND_V(edge_speeds.size() < rows || edge_line.size() < rows || down_angles.size() < rows, Array());

	const float *angles = edge_angles.ptr();
	const float *lengths = edge_lengths.ptr();
	float *swings = edge_swings.ptrw();
	float *speeds = edge_speeds.ptrw();
	Vector2 *line = edge_line.ptrw();
	const float *downs = down_angles.ptr();
	const Vector2 *placed = p_placed.ptr();

	for (int row = fitted; row < rows; row++) {
		const double low = double(row - fitted + 1) / (rows - fitted);
		const double wave = std::sin(clock * FLUTTER_RATE - row * 0.75) * side;
		const double goal = push * mix(0.45, 1.0, low) + wave * FLUTTER * flutter * low;
		const double rate = mix(TOP_RATE, HEM_RATE, low) * own_rate * Math_TAU;
		double speed = speeds[row] + rate * rate * delta * (goal - swings[row]);
		speed /= 1.0 + 2.0 * SWING_DAMPING * rate * delta + rate * rate * delta * delta;
		speeds[row] = speed;
		swings[row] = swings[row] + speed * delta;
	}

	for (int row = 0; row < loose; row++) {
		line[row] = placed[row * columns + column];
	}
	Vector2 spot = line[loose - 1];
	double above = -INFINITY;
	double length = 0.0;
	const int joint_count = joint_places.size();
	for (int row = loose; row < rows; row++) {
		Vector2 outward = Vector2(side, 0.0);
		Vector2 down = Vector2(0.0, 1.0);
		if (downs[row] != 0.0) {
			outward = outward.rotated(downs[row]);
			down = down.rotated(downs[row]);
		}
		double free = 0.0;
		if (row < fitted) {
			const Vector2 piece = placed[row * columns + column] - placed[(row - 1) * columns + column];
			free = std::atan2((double)piece.dot(outward), (double)piece.dot(down));
		} else {
			free = double(angles[row]) + double(swings[row]);
		}
		double angle = most(free, above - max_bend);
		for (int index = 0; index < joint_count; index++) {
			const Vector2 way = joint_places[index] - spot;
			const double ahead = way.dot(down);
			const double reach = joint_reaches[index];
			if (ahead < 0.0 && length >= reach * PASSED) {
				angle = most(angle, 0.0);
				continue;
			}
			double over = std::atan2((double)way.dot(outward), ahead);
			over += std::asin(least(joint_radii[index] / most(way.length(), 0.01), 1.0));
			double highest = KNEE_LIFT;
			if (joint_thighs[index] == 0) {
				highest = side > 0.0 ? SHIN_LIFT_AHEAD : SHIN_LIFT_BEHIND;
			}
			const double start = highest - LIFT_SOFTNESS;
			if (over > start) {
				over = highest - LIFT_SOFTNESS * std::exp((start - over) / LIFT_SOFTNESS);
			}
			if (over > BEHIND || ahead < 0.0) {
				over *= 1.0 - step_smoothly(reach, reach * PASSED, length);
			}
			angle = most(angle, over);
		}
		if (row >= fitted && angle > free) {
			const double swing = angle - angles[row];
			const double speed = (swing - swings[row]) / delta;
			speeds[row] = within(speed, -FASTEST_SEND, FASTEST_SEND);
			swings[row] = swing;
		}
		above = angle;
		length += lengths[row];
		spot += times(times(outward, std::sin(angle)) + times(down, std::cos(angle)), lengths[row]);
		if (has_ground) {
			double height = heights[0];
			if (!is_level) {
				const int end = heights.size() - 1;
				const double place = within((spot.x + ground_reach) / (2.0 * ground_reach), 0.0, 1.0) * end;
				const int left = (int)place < end - 1 ? (int)place : end - 1;
				const double part = place - left;
				if (breaks[left] == 1) {
					height = part < edges[left] ? heights[left] : heights[left + 1];
				} else if (std::isinf(heights[left])) {
					height = INFINITY;
				} else {
					height = mix(heights[left], heights[left + 1], part);
				}
			}
			spot.y = least(spot.y, height);
		}
		line[row] = spot;
	}
	Array done;
	done.append(edge_swings);
	done.append(edge_speeds);
	done.append(edge_line);
	return done;
}

Array QuickCloth::outline(const PackedInt32Array &p_places, const PackedVector2Array &p_shares, int64_t p_columns, const PackedVector2Array &p_grid, int64_t p_smoothing, double p_feather) {
	Array done;
	int count = p_places.size();
	const int64_t on_grid = p_grid.size() - p_columns - 1;
	ERR_FAIL_COND_V(count == 0 || p_shares.size() != count, done);
	PackedVector2Array around;
	around.resize(count);
	{
		Vector2 *to = around.ptrw();
		const Vector2 *grid = p_grid.ptr();
		const Vector2 *shares = p_shares.ptr();
		const int32_t *places = p_places.ptr();
		for (int index = 0; index < count; index++) {
			int64_t place = places[index];
			ERR_FAIL_COND_V(place < 0 || place >= on_grid, done);
			const Vector2 share = shares[index];
			const Vector2 upper = grid[place].lerp(grid[place + 1], share.x);
			place += p_columns;
			to[index] = upper.lerp(grid[place].lerp(grid[place + 1], share.x), share.y);
		}
	}

	PackedVector2Array area = around;
	const int steps = p_smoothing;
	if (count >= 3 && steps > 0) {
		area = PackedVector2Array();
		area.resize(count * (steps + 1));
		Vector2 *smooth = area.ptrw();
		const Vector2 *rough = around.ptr();
		Vector2 before = rough[count - 1];
		Vector2 from = rough[0];
		Vector2 to = rough[1];
		int next = 0;
		for (int index = 0; index < count; index++) {
			const Vector2 after = rough[(index + 2) % count];
			const Vector2 slope = times(to - before, 0.5);
			const Vector2 bend = before - times(from, 2.5) + times(to, 2.0) - times(after, 0.5);
			const Vector2 twist = times(times(from, 3.0) - before - times(to, 3.0) + after, 0.5);
			smooth[next] = from;
			for (int step = 1; step <= steps; step++) {
				const double t = double(step) / double(steps + 1);
				smooth[next + step] = from + times(slope + times(bend + times(twist, t), t), t);
			}
			next += steps + 1;
			before = from;
			from = to;
			to = after;
		}
		count = area.size();
	}
	Geometry2D *geometry = Geometry2D::get_singleton();
	const PackedInt32Array triangles = geometry->triangulate_polygon(area);
	done.append(area);
	done.append(triangles);
	if (triangles.is_empty()) {
		return done;
	}

	const double feather = geometry->is_polygon_clockwise(area) ? -p_feather : p_feather;
	PackedVector2Array points = area;
	points.resize(count * 2);
	Vector2 *faded = points.ptrw();
	std::vector<Vector2> sides(count);
	Vector2 side = Vector2(0.0, -1.0);
	for (int index = 0; index < count; index++) {
		const Vector2 along = faded[index + 1 < count ? index + 1 : 0] - faded[index];
		if (along.length_squared() > 0.000001) {
			side = along.normalized().orthogonal();
		}
		sides[index] = side;
	}
	Vector2 last = side;
	for (int index = 0; index < count; index++) {
		side = sides[index];
		Vector2 middle = (last + side).normalized();
		if (middle == Vector2()) {
			middle = side;
		}
		const double length = least(1.0 / most(middle.dot(side), 0.001), MAX_MITER);
		faded[count + index] = faded[index] + times(times(middle, length), feather);
		last = side;
	}
	done.append(points);
	return done;
}

void QuickCloth::_bind_methods() {
	ClassDB::bind_static_method("QuickCloth", D_METHOD("version"), &QuickCloth::version);
	ClassDB::bind_static_method("QuickCloth", D_METHOD("hang", "sheet", "limbs", "settings", "push"), &QuickCloth::hang);
	ClassDB::bind_static_method("QuickCloth", D_METHOD("lay_edge", "edge", "placed", "joints", "ground", "settings"), &QuickCloth::lay_edge);
	ClassDB::bind_static_method("QuickCloth", D_METHOD("outline", "places", "shares", "columns", "grid", "smoothing", "feather"), &QuickCloth::outline);
}
