#include "quick_motion.h"

#include <cmath>
#include <godot_cpp/classes/curve.hpp>
#include <godot_cpp/classes/random_number_generator.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <limits>
#include <map>
#include <vector>

using namespace godot;

namespace {

constexpr double PI = 3.14159265358979323846;
constexpr double TAU = 2.0 * PI;
constexpr double DEGREE = PI / 180.0;
constexpr double NEVER = std::numeric_limits<double>::infinity();
constexpr double TINY = 0.00001;

// What the functions of GDScript with these jobs do.
inline double least(double a, double b) { return a < b ? a : b; }
inline double most(double a, double b) { return a > b ? a : b; }
inline double within(double value, double low, double high) { return value < low ? low : (value > high ? high : value); }
inline double mix(double from, double to, double share) { return from + (to - from) * share; }
inline double sign(double value) { return value > 0.0 ? 1.0 : (value < 0.0 ? -1.0 : 0.0); }
inline bool is_nothing(double value) { return std::fabs(value) < TINY; }
inline Vector2 vec(double x, double y) { return Vector2((real_t)x, (real_t)y); }
inline Vector2 times(const Vector2 &v, double by) { return v * (real_t)by; }
inline Vector2 over(const Vector2 &v, double by) { return v / (real_t)by; }
inline Vector2 between(const Vector2 &from, const Vector2 &to, double share) { return from.lerp(to, (real_t)share); }
inline Vector2 turned(const Vector2 &v, double by) { return v.rotated((real_t)by); }
inline double long_is(const Vector2 &v) { return v.length(); }
inline double dot(const Vector2 &a, const Vector2 &b) { return a.dot(b); }
inline double angle_to(const Vector2 &a, const Vector2 &b) { return a.angle_to(b); }
inline Transform2D placed(double rotation, const Vector2 &at) { return Transform2D((real_t)rotation, at); }
inline double rotation_of(const Transform2D &t) { return t.get_rotation(); }

inline bool is_about(double a, double b) {
	if (a == b) {
		return true;
	}
	double tolerance = TINY * std::fabs(a);
	if (tolerance < TINY) {
		tolerance = TINY;
	}
	return std::fabs(a - b) < tolerance;
}

inline double smooth(double from, double to, double value) {
	if (is_about(from, to)) {
		if (from <= to) {
			return value <= from ? 0.0 : 1.0;
		}
		return value <= to ? 1.0 : 0.0;
	}
	const double share = within((value - from) / (to - from), 0.0, 1.0);
	return share * share * (3.0 - 2.0 * share);
}

inline double angle_between(double from, double to) {
	const double difference = std::fmod(to - from, TAU);
	return std::fmod(2.0 * difference, TAU) - difference;
}

inline double mix_angle(double from, double to, double share) { return from + angle_between(from, to) * share; }

inline double toward(double from, double to, double step) {
	return std::fabs(to - from) <= step ? to : from + sign(to - from) * step;
}

inline double wrapped(double value, double low, double high) {
	const double range = high - low;
	const double result = value - (range * std::floor((value - low) / range));
	return is_about(result, high) ? low : result;
}

inline double share_of(double value) {
	double left = std::fmod(value, 1.0);
	if (left < 0.0) {
		left += 1.0;
	}
	return left + 0.0;
}

// The numbers of an ActionFrame.
enum {
	HIPS_X,
	HIPS_Y,
	HIPS_TURN,
	NEAR_FOOT_X,
	NEAR_FOOT_Y,
	NEAR_FOOT_PITCH,
	FAR_FOOT_X,
	FAR_FOOT_Y,
	FAR_FOOT_PITCH,
	TORSO,
	CHEST_TURN,
	HEAD,
	SPIN,
	NEAR_ARM_ANGLE,
	NEAR_ARM_REACH,
	FAR_ARM_ANGLE,
	FAR_ARM_REACH,
	NEAR_HANDHOLD_X,
	NEAR_HANDHOLD_Y,
	FAR_HANDHOLD_X,
	FAR_HANDHOLD_Y,
	FAR_HAND_ON_WEAPON,
	FAR_GRIP,
	WEAPON_SLIDE,
	WEAPON_ANGLE,
	WEAPON_ROLL,
	WEAPON_TILT,
	SHIELD_ANGLE,
	SHIELD_TURN,
	TRAVEL_X,
	TRAVEL_Y,
	COUNT
};

// Kinds and choices of an ActionClip.
enum { ATTACK, DEFENSE };
enum { ALWAYS, STANDING };
enum { WITH_NEAR_FOOT = 3, WITH_FAR_FOOT };

struct Spring {
	double value = 0.0;
	double speed = 0.0;
	double before = 0.0;
	double k1 = 0.0, k2 = 0.0, k3 = 0.0;

	Spring() {}
	Spring(double frequency, double damping, double response, double start = 0.0) {
		configure(frequency, damping, response);
		value = start;
		before = start;
	}
	void configure(double frequency, double damping, double response) {
		const double omega = TAU * most(frequency, 0.001);
		k1 = damping / (PI * most(frequency, 0.001));
		k2 = 1.0 / (omega * omega);
		k3 = response * damping / omega;
	}
	double update(double delta, double target) {
		if (delta <= 0.0) {
			return value;
		}
		const double target_speed = (target - before) / delta;
		before = target;
		const double stable = most(k2, most(delta * delta / 2.0 + delta * k1 / 2.0, delta * k1));
		value += delta * speed;
		speed += delta * (target + k3 * target_speed - value - k1 * speed) / stable;
		return value;
	}
};

struct Spring2 {
	Vector2 value, speed, before;
	double k1 = 0.0, k2 = 0.0, k3 = 0.0;
	bool is_set = false;

	void start(const Vector2 &at) {
		value = at;
		before = at;
		speed = Vector2();
		is_set = true;
	}
	void configure(double frequency, double damping, double response) {
		const double omega = TAU * most(frequency, 0.001);
		k1 = damping / (PI * most(frequency, 0.001));
		k2 = 1.0 / (omega * omega);
		k3 = response * damping / omega;
	}
	Vector2 update(double delta, const Vector2 &target) {
		if (delta <= 0.0) {
			return value;
		}
		const Vector2 target_speed = over(target - before, delta);
		before = target;
		const double stable = most(k2, most(delta * delta / 2.0 + delta * k1 / 2.0, delta * k1));
		value += times(speed, delta);
		speed += over(times(target + times(target_speed, k3) - value - times(speed, k1), delta), stable);
		return value;
	}
};

struct Bone {
	StringName name;
	int parent = -1;
	// A name that is not a bone of this body has a place to write to all the same.
	bool is_there = false;
	double rest_rotation = 0.0;
	Vector2 rest_position;
	Vector2 tip;
};

struct FootTarget {
	bool is_there = false;
	bool has_stance = false;
	Vector2 ground;
	double lift = 0.0;
	double pitch = 0.0;
	Vector2 standing;
	Vector2 rest;
};

struct Held {
	bool is_there = false;
	double angle = 0.0, roll = 0.0, tilt = 0.0, slide = 0.0, far_hand = 0.0, far_grip = 0.0, stowed = 0.0, firmness = 0.0;
	Vector2 striking_end = Vector2(INFINITY, INFINITY);
};

struct Shield {
	bool is_there = false;
	double angle = 0.0, turn = 0.0, stowed = 0.0;
	bool covers_body = false;
};

struct Clip {
	bool is_there = false;
	int serial = 0;
	int kind = 0, legs = 0, strikes_with = 0;
	double strike_from = 0.0, strike_to = 0.0, next_from = 0.0, lead_out = 0.0, aim_share = 0.0;
	bool handholds = false, keeps_hold = false, moves_shield = false, follows_slope = false, stows_weapon = false;
	bool works_in_air = false, leaves_ground = false, aims_leg = false, far_arm_in_front = false, lets_look = false;
	bool strikes() const { return strike_to > strike_from; }
	bool frees_hands() const { return handholds || stows_weapon; }
};

struct Hold {
	Vector2 arm;
	double arm_swing = 0.0, weapon_angle = 0.0, weapon_roll = 0.0, weapon_slide = 0.0, far_hand = 0.0, far_grip = 0.0;
	double torso = 0.0, chest_turn = 0.0, stance = 0.0, crouch = 0.0;
};

struct ShieldHold {
	Vector2 arm;
	double arm_swing = 0.0, angle = 0.0, turn = 0.0;
};

struct Drawing {
	bool is_there = false;
	std::vector<float> times;
	std::vector<std::vector<float>> values, slopes;
	std::vector<Vector2> steps[2];

	double sample(int channel, double time) const {
		const int last = (int)times.size() - 1;
		if (time <= times[0]) {
			return values[0][channel];
		}
		if (time >= times[last]) {
			return values[last][channel];
		}
		int low = 0;
		int high = last + 1;
		while (low < high) {
			const int middle = (low + high) / 2;
			if ((float)time < times[middle]) {
				high = middle;
			} else {
				low = middle + 1;
			}
		}
		int index = low - 1;
		index = index < 0 ? 0 : (index > last - 1 ? last - 1 : index);
		const double span = (double)times[index + 1] - (double)times[index];
		const double t = (time - times[index]) / span;
		const double t2 = t * t;
		const double t3 = t2 * t;
		const double from = values[index][channel];
		const double to = values[index + 1][channel];
		const double slope_from = slopes[index][channel] * span;
		const double slope_to = slopes[index + 1][channel] * span;
		return from * (2.0 * t3 - 3.0 * t2 + 1.0) + slope_from * (t3 - 2.0 * t2 + t) + to * (3.0 * t2 - 2.0 * t3) + slope_to * (t3 - t2);
	}
};

// GroundProfile.
struct Ground {
	static constexpr int SPOTS = 13;
	static constexpr double UNDERFOOT = 0.17;
	bool is_known = false;
	float heights[SPOTS] = {};
	float edges[SPOTS] = {};
	bool breaks[SPOTS] = {};
	bool is_found = false;
	bool is_level = false;
	double reach = 1.0;
	double top = NEVER;

	double height_at(double x) const {
		if (!is_known) {
			return NEVER;
		}
		if (is_level) {
			return heights[0];
		}
		const double place = within((x + reach) / (2.0 * reach), 0.0, 1.0) * (SPOTS - 1);
		int left = (int)place;
		left = left < SPOTS - 2 ? left : SPOTS - 2;
		const double part = place - left;
		if (breaks[left]) {
			return part < edges[left] ? heights[left] : heights[left + 1];
		}
		if (heights[left] == INFINITY) {
			return NEVER;
		}
		return mix(heights[left], heights[left + 1], part);
	}
	double slope_between(double back, double front) const {
		const double from = height_at(back);
		const double to = height_at(front);
		if (from == NEVER || to == NEVER || front - back < 1.0) {
			return 0.0;
		}
		return std::atan2(to - from, front - back);
	}
	double slope_underfoot() const {
		if (!is_known) {
			return 0.0;
		}
		const int middle = SPOTS / 2;
		if (breaks[middle - 1] || breaks[middle]) {
			return 0.0;
		}
		return slope_between(-UNDERFOOT * reach, UNDERFOOT * reach);
	}
	double depth_of(const Transform2D &place, const std::vector<Vector2> &points) const {
		double deepest = -NEVER;
		if (is_level) {
			for (const Vector2 &point : points) {
				const double y = place.xform(point).y;
				if (y > deepest) {
					deepest = y;
				}
			}
			return deepest - heights[0];
		}
		for (const Vector2 &point : points) {
			const Vector2 at = place.xform(point);
			deepest = most(deepest, at.y - height_at(at.x));
		}
		return deepest;
	}
};

// TwoBoneIK.
Vector2 solve_joint(const Vector2 &root, const Vector2 &target, double upper, double lower, const Vector2 &bend) {
	const Vector2 to_target = target - root;
	const Vector2 direction = long_is(to_target) > 0.0001 ? to_target.normalized() : Vector2(0, 1);
	const double min_reach = std::fabs(upper - lower) + 0.001;
	const double max_reach = upper + lower - 0.001;
	const double distance = within(long_is(to_target), min_reach, max_reach);
	const double along = (upper * upper + distance * distance - lower * lower) / (2.0 * distance);
	const double height = std::sqrt(most(upper * upper - along * along, 0.0));
	Vector2 side = Vector2(-direction.y, direction.x);
	if (dot(side, bend) < 0.0) {
		side = -side;
	}
	return root + times(direction, along) + times(side, height);
}

// LegJoints.
const Vector2 THIGH_LIMITS = vec(-140.0 * DEGREE, 62.0 * DEGREE);
const Vector2 KNEE_LIMITS = vec(0.0, 150.0 * DEGREE);
const Vector2 ANKLE_LIMITS = vec(-48.0 * DEGREE, 66.0 * DEGREE);

double within_joint(const Vector2 &limits, double angle) {
	const double middle = ((double)limits.x + (double)limits.y) / 2.0;
	const double each_way = ((double)limits.y - (double)limits.x) / 2.0;
	const double turn = wrapped(angle - middle, -PI, PI);
	const double past = (std::fabs(turn) - each_way) / (PI - each_way);
	if (past <= 0.0) {
		return middle + turn;
	}
	return middle + sign(turn) * each_way * (1.0 - smooth(0.0, 1.0, past));
}

// ArmSolver.
constexpr double FURTHEST_BACK = -120.0 * DEGREE;
struct Arm {
	bool is_there = false;
	int upper = -1, fore = -1;
	Vector2 shoulder, elbow, hand, palm;
	double upper_length = 0.0, fore_length = 0.0;

	double length() const { return upper_length + fore_length; }
	Vector2 polar() const {
		const Vector2 to_hand = hand - shoulder;
		const double angle = wrapped(std::atan2((double)to_hand.x, (double)to_hand.y), FURTHEST_BACK, FURTHEST_BACK + TAU);
		return vec(angle, long_is(to_hand) / length());
	}
	Vector2 point_at(double angle, double reach) const {
		return shoulder + times(times(vec(std::sin(angle), std::cos(angle)), reach), length());
	}
};

} // namespace

namespace godot {

struct Layer;

struct Motion {
	std::vector<Bone> bones;
	std::map<StringName, int> places;
	int real_bones = 0;
	std::vector<Node2D *> nodes;
	std::vector<std::unique_ptr<Layer>> layers;

	// The Pose.
	std::vector<double> rotations;
	std::vector<Vector2> offsets;
	std::vector<Vector2> scales;
	std::vector<FootTarget> feet;
	std::vector<char> afloat;
	bool has_afloat = false;
	Held held;
	Shield shield;
	double aim_turn = 0.0;
	bool far_arm_in_front = false;
	double spin = 0.0;
	Vector2 spin_center;
	double ground_tilt = 0.0;
	Vector2 body_scale = Vector2(1, 1);

	// The MotionContext.
	double delta = 0.0;
	double facing = 1.0;
	bool just_turned = false;
	double body_turn = 1.0;
	Vector2 rig_velocity;
	double move_amount = 0.0, run_amount = 0.0, air_amount = 0.0;
	double rig_scale = 1.0;
	double aim = 0.0;
	double leg_length = 1.0;
	Transform2D rig_to_world;
	Vector2 velocity;
	bool on_floor = true, just_landed = false, has_look_target = false, is_gliding = false;
	double impact_speed = 0.0;
	Vector2 look_target;
	Callable probe;
	bool has_probe = false;
	std::map<int, Vector2> elbows;

	// The ActionPlayer.
	Clip clip;
	Drawing drawing;
	float frame[COUNT] = {};
	double time = 0.0;
	double clip_weight = 0.0;
	Vector2 moved;
	Vector2 clip_velocity;
	bool is_leaving = false, is_airborne = false;

	// The styles.
	bool has_weapon = false, has_weapon_holds = false;
	Hold holds[4];
	Vector2 weapon_stowed_place;
	double weapon_stowed_angle = 0.0, heft = 1.0;
	bool has_shield = false, has_shield_holds = false;
	ShieldHold shield_holds[4];
	Vector2 shield_stowed_place;
	double steadiness = 0.0;

	// What the layers of this game share.
	double recoil_turn = 0.0;
	Vector2 recoil_shift;
	bool recoil_rests = true;
	double room_ahead = NEVER;

	bool has_ground = false;
	Ground ground;
	struct BodyGround *body_ground = nullptr;
	std::unique_ptr<struct BodyGround> body_ground_owner;

	~Motion();

	int place_of(const StringName &name) {
		const auto found = places.find(name);
		if (found != places.end()) {
			return found->second;
		}
		Bone bone;
		bone.name = name;
		bones.push_back(bone);
		const int place = (int)bones.size() - 1;
		places[name] = place;
		rotations.push_back(0.0);
		offsets.push_back(Vector2());
		scales.push_back(Vector2(1, 1));
		feet.push_back(FootTarget());
		afloat.push_back(0);
		return place;
	}
	std::vector<int> places_of(const Array &names) {
		std::vector<int> found;
		for (int index = 0; index < names.size(); index++) {
			found.push_back(place_of(names[index]));
		}
		return found;
	}
	bool is_bone(int bone) const { return bone >= 0 && bones[bone].is_there; }
	bool is_root(int bone) const { return bones[bone].parent < 0; }

	void reset() {
		const int count = (int)bones.size();
		for (int index = 0; index < count; index++) {
			rotations[index] = 0.0;
			offsets[index] = Vector2();
			scales[index] = Vector2(1, 1);
			feet[index] = FootTarget();
			afloat[index] = 0;
		}
		has_afloat = false;
		held = Held();
		shield = Shield();
		aim_turn = 0.0;
		far_arm_in_front = false;
		spin = 0.0;
		ground_tilt = 0.0;
		body_scale = Vector2(1, 1);
	}

	double at(int channel) const { return frame[channel]; }
	Vector2 pair(int channel) const { return Vector2(frame[channel], frame[channel + 1]); }

	Transform2D local(int bone) const {
		const Bone &known = bones[bone];
		return placed(known.rest_rotation + rotations[bone], known.rest_position + offsets[bone]);
	}
	Transform2D whole(int bone, bool at_rest = false) const {
		if (!is_bone(bone)) {
			return Transform2D();
		}
		int line[32];
		int count = 0;
		for (int step = bone; step >= 0 && count < 32; step = bones[step].parent) {
			line[count++] = step;
		}
		Transform2D result;
		while (count > 0) {
			count--;
			const int step = line[count];
			result *= at_rest ? placed(bones[step].rest_rotation, bones[step].rest_position) : local(step);
		}
		return result;
	}
	void aim_bone(int bone, const Vector2 &point, const Vector2 &direction, double max_angle, double amount) {
		const Transform2D transform = whole(bone);
		const Vector2 current = transform.basis_xform(point);
		if (long_is(current) < 0.0001 || long_is(direction) < 0.0001) {
			return;
		}
		const double turn = within(angle_to(current, direction), -max_angle, max_angle);
		rotations[bone] += turn * amount;
	}

	Arm read_arm(int fore, const Vector2 &grip = Vector2(), bool at_rest = false) const {
		Arm arm;
		if (!is_bone(fore) || is_root(fore)) {
			return arm;
		}
		const Bone &bone = bones[fore];
		const Transform2D shoulder = whole(bone.parent, at_rest);
		const Transform2D elbow = shoulder * (at_rest ? placed(bone.rest_rotation, bone.rest_position) : local(fore));
		arm.is_there = true;
		arm.fore = fore;
		arm.upper = bone.parent;
		arm.palm = grip != Vector2() ? grip : times(bone.tip, 1.2);
		arm.shoulder = shoulder.get_origin();
		arm.elbow = elbow.get_origin();
		arm.hand = elbow.xform(arm.palm);
		arm.upper_length = long_is(bone.rest_position);
		arm.fore_length = long_is(arm.palm);
		return arm;
	}
	void reach(const Arm &arm, const Vector2 &target) {
		Vector2 to_target = target - arm.shoulder;
		const double longest = arm.length() * 0.995;
		if (long_is(to_target) > longest) {
			to_target = times(to_target.normalized(), longest);
		}
		const double angle = std::atan2((double)to_target.x, (double)to_target.y);
		const Vector2 elbow_side = vec(-std::cos(angle), std::sin(angle));
		const Vector2 elbow = solve_joint(arm.shoulder, arm.shoulder + to_target, arm.upper_length, arm.fore_length, elbow_side);
		aim_bone(arm.upper, bones[arm.fore].rest_position, elbow - arm.shoulder, PI, 1.0);
		aim_bone(arm.fore, arm.palm, arm.shoulder + to_target - elbow, PI, 1.0);
	}
	void settle_elbow(int fore, bool helping) {
		const Arm arm = read_arm(fore);
		if (!arm.is_there) {
			return;
		}
		Vector2 to_hand = arm.hand - arm.shoulder;
		if (long_is(to_hand) < 0.01) {
			to_hand = vec(0.0, 0.01);
		}
		const Vector2 along = to_hand.normalized();
		const double distance = long_is(to_hand);
		const double upper_square = arm.upper_length * arm.upper_length;
		const double uneven = upper_square - arm.fore_length * arm.fore_length;
		constexpr double CLOSE = 10.0;
		const double middle = distance / 2.0 + uneven / (2.0 * most(distance, CLOSE));
		Vector2 bend = Vector2(-along.y, along.x);
		bend *= (real_t)std::sqrt(most(upper_square - middle * middle, 0.0));
		double wanted = 1.0;
		if (helping) {
			wanted = within(along.x * 2.5, -1.0, 1.0);
		}
		double side = wanted;
		const auto before = elbows.find(fore);
		if (before != elbows.end() && long_is(bend) > 0.01) {
			side = within(dot(before->second, bend) / (double)bend.length_squared(), -1.0, 1.0);
			side = toward(side, wanted, 2.0 * delta / 0.2);
		}
		const Vector2 elbow = arm.shoulder + times(along, middle) + times(bend, side);
		elbows[fore] = elbow - arm.shoulder;
		if (side >= 1.0 && distance > CLOSE) {
			return;
		}
		const Vector2 rest_elbow = bones[fore].rest_position;
		aim_bone(arm.upper, rest_elbow, elbow - arm.shoulder, PI, 1.0);
		const double seen = elbow.distance_to(arm.shoulder);
		offsets[fore] += times(rest_elbow, seen / arm.upper_length - 1.0);
		aim_bone(fore, arm.palm, arm.hand - elbow, PI, 1.0);
		scales[fore] *= vec(1.0, (double)arm.hand.distance_to(elbow) / arm.fore_length);
	}

	double angle_to_target(const Vector2 &eye) const {
		if (!has_look_target) {
			return 0.0;
		}
		const Vector2 way = rig_to_world.affine_inverse().xform(look_target) - eye;
		return std::atan2((double)way.y, std::fabs((double)way.x)) * smooth(0.0, leg_length * 0.5, long_is(way));
	}
	double ground_distance() const {
		if (!on_floor) {
			return 0.0;
		}
		const bool is_backward = aim != 0.0 && rig_velocity.x < 0.0;
		return long_is(rig_velocity) * delta * (is_backward ? -1.0 : 1.0);
	}
	// WeaponHoldLayer.get_shares.
	void get_shares(float *shares) const {
		const double on_ground = 1.0 - air_amount;
		const double move = smooth(0.05, 0.55, move_amount);
		const double run = smooth(0.1, 0.55, run_amount) * move;
		shares[0] = (float)((1.0 - move) * on_ground);
		shares[1] = (float)((move - run) * on_ground);
		shares[2] = (float)(run * on_ground);
		shares[3] = (float)air_amount;
	}
	double shoulder_shift(int upper, double turn) const {
		double shift = turn * 0.2 * leg_length;
		if (is_bone(upper) && sign(bones[upper].rest_position.x) == sign(turn)) {
			shift *= 0.2;
		}
		return shift;
	}

	void turn_around(const Vector2 &center, double angle) {
		if (is_nothing(angle)) {
			return;
		}
		std::map<int, Transform2D> undone;
		for (int bone = 0; bone < real_bones; bone++) {
			if (is_root(bone)) {
				Vector2 origin = bones[bone].rest_position + offsets[bone];
				const Transform2D before = placed(rotations[bone], origin);
				offsets[bone] += turned(origin - center, angle) + center - origin;
				rotations[bone] += angle;
				origin = bones[bone].rest_position + offsets[bone];
				undone[bone] = placed(rotations[bone], origin).affine_inverse() * before;
			} else if (afloat[bone] && undone.count(bones[bone].parent)) {
				const Vector2 place = bones[bone].rest_position + offsets[bone];
				offsets[bone] += undone[bones[bone].parent].xform(place) - place;
				rotations[bone] += -angle;
			}
		}
	}
	void move_all(const Vector2 &amount) {
		for (int bone = 0; bone < real_bones; bone++) {
			if (is_root(bone)) {
				offsets[bone] += amount;
			} else if (afloat[bone]) {
				offsets[bone] += turned(-amount, -rotations[bones[bone].parent]);
			}
		}
	}
};

struct Layer {
	bool is_enabled = true;
	double weight = 1.0;
	bool is_chain = false;
	virtual ~Layer() {}
	virtual void read(Motion &m, Object *from) {}
	virtual void apply(Motion &m) {}
	virtual void finish(Motion &m) {}
	virtual void reset() {}
};

} // namespace godot

namespace {

double number(Object *from, const char *name) { return from->get(StringName(name)); }
bool truth(Object *from, const char *name) { return from->get(StringName(name)); }
Vector2 vector(Object *from, const char *name) { return from->get(StringName(name)); }
int bone(Motion &m, Object *from, const char *name) { return m.place_of(from->get(StringName(name))); }
std::vector<int> row(Motion &m, Object *from, const char *name) { return m.places_of(from->get(StringName(name))); }
Object *thing(Object *from, const char *name) { return from->get(StringName(name)); }

struct Curved {
	Ref<Curve> curve;
	void read(Object *from, const char *name) { curve = from->get(StringName(name)); }
	double at(double phase) const { return curve.is_valid() ? (double)curve->sample((real_t)share_of(phase)) : 0.0; }
};

struct IdleBreath : Layer {
	int chest = -1, head = -1, hips = -1;
	std::vector<int> upper_arms;
	double breaths = 0.0, chest_rise = 0.0, shoulder_rise = 0.0, head_nod = 0.0, sway = 0.0, sway_time = 1.0, keep = 0.0;
	double time = 0.0;

	void read(Motion &m, Object *from) override {
		chest = bone(m, from, "chest_bone");
		head = bone(m, from, "head_bone");
		hips = bone(m, from, "hips_bone");
		upper_arms = row(m, from, "upper_arms");
		breaths = number(from, "breaths_per_minute");
		chest_rise = number(from, "chest_rise");
		shoulder_rise = number(from, "shoulder_rise");
		head_nod = number(from, "head_nod");
		sway = number(from, "sway");
		sway_time = number(from, "sway_time");
		keep = number(from, "keep_while_moving");
	}
	void reset() override { time = 0.0; }
	double drift(double at) const {
		const double turn = at / sway_time * TAU;
		return std::sin(turn) * 0.7 + std::sin(turn * 0.618 + 1.3) * 0.3;
	}
	void apply(Motion &m) override {
		time += m.delta;
		const double phase = share_of(time * breaths / 60.0);
		constexpr double INHALE = 0.4;
		double breath = phase < INHALE ? smooth(0.0, 1.0, phase / INHALE) : 1.0 - smooth(0.0, 1.0, (phase - INHALE) / (1.0 - INHALE));
		breath *= weight * mix(1.0, keep, m.move_amount);
		m.offsets[chest] += vec(0.0, -chest_rise * breath);
		m.rotations[head] += -head_nod * breath;
		for (int arm : upper_arms) {
			m.offsets[arm] += vec(0.0, -shoulder_rise * breath);
		}
		const double still = weight * (1.0 - m.move_amount) * (1.0 - m.air_amount);
		const double moved = drift(time) * still;
		m.offsets[hips] += vec(moved * sway, std::fabs(moved) * sway * 0.25);
		const double lean = sway * DEGREE;
		m.rotations[chest] += -moved * lean;
		m.rotations[head] += drift(time - 0.25) * still * lean * 0.8;
		for (int index = 0; index < (int)upper_arms.size(); index++) {
			const double hang = drift(time - 0.55 - 0.2 * (double)index) * still;
			m.rotations[upper_arms[index]] += hang * lean * 1.4;
		}
	}
};

struct Gait {
	bool is_there = false;
	double stride = 1.0, ground_share = 0.5, pelvis_twist = 0.0, chest_twist = 0.0;
	Curved thigh, knee, foot, shoulder, elbow, hips_height, torso;
	void read(Object *from) {
		is_there = from != nullptr;
		if (!is_there) {
			return;
		}
		stride = number(from, "stride");
		ground_share = number(from, "ground_share");
		pelvis_twist = number(from, "pelvis_twist");
		chest_twist = number(from, "chest_twist");
		thigh.read(from, "thigh");
		knee.read(from, "knee");
		foot.read(from, "foot");
		shoulder.read(from, "shoulder");
		elbow.read(from, "elbow");
		hips_height.read(from, "hips_height");
		torso.read(from, "torso");
	}
};

struct GaitCycle : Layer {
	struct Leg {
		bool is_there = false;
		int thigh = -1;
		double thigh_length = 0.0, shin_length = 0.0, toe_length = 0.0, hip_ahead = 0.0, hip_height = 0.0;
		Vector2 rest_foot;
		double amount = 0.0;
	};
	int hips = -1, spine = -1, head = -1, leading_foot = -1;
	std::vector<int> feet, upper_arms, forearms;
	Gait walk, run;
	double stride_scale = 1.0, lift_scale = 1.0, bounce_scale = 1.0, arm_scale = 1.0, torso_scale = 1.0, variation = 0.0;
	double stand_spread = 0.0, stand_ease = 0.0;

	double travel = 0.0;
	std::vector<Leg> legs;
	double leg_length = 1.0;
	int first_to_stop = -1;

	void read(Motion &m, Object *from) override {
		hips = bone(m, from, "hips_bone");
		spine = bone(m, from, "spine_bone");
		head = bone(m, from, "head_bone");
		leading_foot = bone(m, from, "leading_foot");
		feet = row(m, from, "feet");
		upper_arms = row(m, from, "upper_arms");
		forearms = row(m, from, "forearms");
		walk.read(thing(from, "walk"));
		run.read(thing(from, "run"));
		stride_scale = number(from, "stride_scale");
		lift_scale = number(from, "lift_scale");
		bounce_scale = number(from, "bounce_scale");
		arm_scale = number(from, "arm_scale");
		torso_scale = number(from, "torso_scale");
		variation = number(from, "variation");
		stand_spread = number(from, "stand_spread");
		stand_ease = number(from, "stand_ease");
	}
	void reset() override {
		travel = 0.0;
		legs.clear();
		leg_length = 1.0;
		first_to_stop = -1;
	}
	void measure(Motion &m) {
		legs.assign(feet.size(), Leg());
		for (int index = 0; index < (int)feet.size(); index++) {
			const int foot = feet[index];
			if (!m.is_bone(foot) || m.is_root(foot) || m.is_root(m.bones[foot].parent)) {
				continue;
			}
			const int shin = m.bones[foot].parent;
			Leg &leg = legs[index];
			leg.is_there = true;
			leg.thigh = m.bones[shin].parent;
			leg.thigh_length = long_is(m.bones[shin].rest_position);
			leg.shin_length = long_is(m.bones[foot].rest_position);
			leg.toe_length = long_is(m.bones[foot].tip);
			leg.rest_foot = m.whole(foot, true).get_origin();
			const Vector2 hip = m.whole(leg.thigh, true).get_origin();
			leg.hip_ahead = (double)hip.x - (double)leg.rest_foot.x;
			leg.hip_height = (double)leg.rest_foot.y - (double)hip.y;
			leg_length = leg.thigh_length + leg.shin_length;
		}
	}
	static double read_mix(const Curved &walking, const Curved &running, double walk_phase, double run_phase, double amount) {
		if (amount <= 0.0) {
			return walking.at(walk_phase);
		}
		if (amount >= 1.0) {
			return running.at(run_phase);
		}
		return mix(walking.at(walk_phase), running.at(run_phase), amount);
	}
	static double matching(double phase, double planted, double ground_share) {
		if (phase <= planted) {
			return phase / planted * ground_share;
		}
		return ground_share + (phase - planted) / (1.0 - planted) * (1.0 - ground_share);
	}
	double read_leg(const Curved &walking, const Curved &running, double phase, double planted, double amount) const {
		return read_mix(walking, running, matching(phase, planted, walk.ground_share), matching(phase, planted, run.ground_share), amount);
	}
	double hips_height(double phase, double running) const {
		return read_mix(walk.hips_height, run.hips_height, phase, phase, running) * bounce_scale / 100.0;
	}
	double torso_lean(double phase, double running) const { return read_mix(walk.torso, run.torso, phase, phase, running) * DEGREE; }
	double foot_angle(double phase, double planted, double running) const { return read_leg(walk.foot, run.foot, phase, planted, running) * DEGREE; }
	static double heel_rise(const Leg &leg, double angle) { return leg.toe_length * most(std::sin(angle), 0.0); }
	Vector2 swing_spot(const Leg &leg, double phase, double planted, double running, double twist) const {
		const double thigh = read_leg(walk.thigh, run.thigh, phase, planted, running) * DEGREE;
		const double shin = thigh - read_leg(walk.knee, run.knee, phase, planted, running) * DEGREE;
		const double ahead = std::sin(thigh) * leg.thigh_length + std::sin(shin) * leg.shin_length;
		const double below = std::cos(thigh) * leg.thigh_length + std::cos(shin) * leg.shin_length;
		const double length = leg.thigh_length + leg.shin_length;
		const double up = hips_height(phase * (double)feet.size(), running) * length;
		return vec(ahead + leg.hip_ahead + std::cos(phase * TAU) * twist * length, leg.hip_height + up - below);
	}
	double planted_x(const Leg &leg, double phase, double planted, double running, double stride, double twist) const {
		const double roll = 1.0 - std::cos(most(foot_angle(phase, planted, running), 0.0));
		return swing_spot(leg, 0.0, planted, running, twist).x - phase * stride + leg.toe_length * roll;
	}
	Vector3 foot_step(const Leg &leg, double phase, double running, double stride, double twist) const {
		phase = share_of(phase);
		const double planted = mix(walk.ground_share, run.ground_share, running);
		const double angle = foot_angle(phase, planted, running);
		if (phase < planted) {
			return Vector3((real_t)planted_x(leg, phase, planted, running, stride, twist), 0, (real_t)angle);
		}
		const double swing = (phase - planted) / (1.0 - planted);
		Vector2 spot = swing_spot(leg, phase, planted, running, twist);
		const Vector2 leaving = swing_spot(leg, planted, planted, running, twist);
		const Vector2 meeting = swing_spot(leg, 1.0, planted, running, twist);
		const Vector2 toe_off = vec(planted_x(leg, planted, planted, running, stride, twist), heel_rise(leg, foot_angle(planted, planted, running)));
		spot += between(toe_off - leaving, Vector2(0, -meeting.y), smooth(0.0, 1.0, swing));
		const double lift = most(spot.y - heel_rise(leg, angle), 0.0);
		return Vector3(spot.x, (real_t)(lift * lift_scale), (real_t)angle);
	}
	double vary(double offset) const {
		return 1.0 + variation * 0.5 * (std::sin(travel * 2.17 + offset) + std::sin(travel * 3.71 + offset * 1.7));
	}
	double foot_amount(const Motion &m, int foot) const {
		if (first_to_stop < 0) {
			return m.move_amount;
		}
		if (foot == first_to_stop) {
			return within(m.move_amount * 2.0 - 1.0, 0.0, 1.0);
		}
		return within(m.move_amount * 2.0, 0.0, 1.0);
	}
	void apply(Motion &m) override {
		if (!walk.is_there || !run.is_there) {
			return;
		}
		if (legs.empty()) {
			measure(m);
		}
		const double running = m.run_amount;
		const double stride = mix(walk.stride, run.stride, running) * stride_scale * leg_length;
		const double step_size = most(m.move_amount, 0.35);
		travel += m.ground_distance() / most(stride * step_size, 0.001);
		const double count = (double)feet.size();
		for (int index = 0; index < (int)feet.size(); index++) {
			if (m.air_amount > 0.95 && feet[index] == leading_foot) {
				travel = std::floor(travel) + 0.96;
				travel -= (double)index / count;
				break;
			}
		}
		const double grounded = weight * (1.0 - m.air_amount);
		const double move = m.move_amount * grounded;
		if (!m.on_floor || std::fabs((double)m.rig_velocity.x) > 12.0) {
			first_to_stop = -1;
		} else if (first_to_stop < 0) {
			const double planted = mix(walk.ground_share, run.ground_share, running);
			for (int index = 0; index < (int)feet.size(); index++) {
				const double phase = share_of(travel + (double)index / count);
				if (phase >= planted || first_to_stop < 0) {
					first_to_stop = feet[index];
				}
			}
		}
		for (int index = 0; index < (int)feet.size(); index++) {
			if (legs[index].is_there) {
				move_leg(m, legs[index], feet[index], travel + (double)index / count, stride);
			}
		}
		const double step_phase = travel * most(count, 1.0);
		const double height = hips_height(step_phase, running) * leg_length;
		m.offsets[hips] += vec(0.0, -height * move);
		const double change = torso_scale * move * vary(1.3);
		m.rotations[spine] += torso_lean(step_phase, running) * change;
		m.rotations[head] += -torso_lean(step_phase - 0.12, running) * change * 0.8;
		m.offsets[hips] += vec(0.0, stand_ease * (1.0 - m.move_amount) * grounded);
		const double facing = within(m.body_turn, 0.0, 1.0);
		for (int index = 0; index < (int)upper_arms.size(); index++) {
			move_arm(m, index, travel + (double)index / (double)upper_arms.size(), running, move * facing);
		}
	}
	void move_leg(Motion &m, Leg &leg, int foot, double phase, double stride) {
		const double amount = foot_amount(m, foot);
		leg.amount = mix(leg.amount, amount, 1.0 - std::exp(-24.0 * m.delta));
		const double move = leg.amount * weight * (1.0 - m.air_amount);
		const double twist = mix(walk.pelvis_twist, run.pelvis_twist, m.run_amount) / 100.0;
		const double hip_shift = std::cos(phase * TAU) * twist * torso_scale * leg_length;
		m.offsets[leg.thigh] += vec(hip_shift * move, 0.0);
		Vector3 step;
		if (move > 0.00001) {
			step = foot_step(leg, phase, m.run_amount, stride, twist * torso_scale);
		}
		const double place = leg.rest_foot.x >= 0.0 ? 1.0 : -1.0;
		const double stand = place * stand_spread * 0.5 * (1.0 - move);
		const double standing = place * stand_spread * 0.5;
		FootTarget &target = m.feet[foot];
		target.is_there = true;
		target.has_stance = true;
		target.rest = leg.rest_foot;
		target.standing = leg.rest_foot + vec(standing, 0.0);
		target.ground = leg.rest_foot + vec(step.x * move + stand, 0.0);
		target.lift = step.y * move;
		target.pitch = step.z * move;
	}
	void move_arm(Motion &m, int index, double phase, double running, double move) {
		double swing = read_mix(walk.shoulder, run.shoulder, phase, phase, running);
		swing *= arm_scale * vary((double)index * 2.1);
		m.rotations[upper_arms[index]] += -(swing * DEGREE) * move;
		const double twist = mix(walk.chest_twist, run.chest_twist, running) / 100.0;
		const double carried = std::cos((phase + 0.03) * TAU) * twist * torso_scale * leg_length;
		m.offsets[upper_arms[index]] += vec(carried * move, 0.0);
		if (index < (int)forearms.size()) {
			const double bend = read_mix(walk.elbow, run.elbow, phase, phase, running);
			m.rotations[forearms[index]] += -(bend * DEGREE) * move;
		}
	}
};

struct BodyLean : Layer {
	int spine = -1, head = -1;
	double speed_lean = 0.0, acceleration_lean = 0.0, max_lean = 0.0, head_counter = 0.0, frequency = 1.0, damping = 1.0, response = 0.0;
	Spring spring;
	double previous_speed = 0.0;

	void read(Motion &m, Object *from) override {
		spine = bone(m, from, "spine_bone");
		head = bone(m, from, "head_bone");
		speed_lean = number(from, "speed_lean");
		acceleration_lean = number(from, "acceleration_lean");
		max_lean = number(from, "max_lean");
		head_counter = number(from, "head_counter");
		frequency = number(from, "frequency");
		damping = number(from, "damping");
		response = number(from, "response");
	}
	void reset() override {
		spring = Spring();
		previous_speed = 0.0;
	}
	void apply(Motion &m) override {
		spring.configure(frequency, damping, response);
		const double speed = m.rig_velocity.x * m.facing;
		const double direction = within(speed / 60.0, -1.0, 1.0);
		double acceleration = 0.0;
		if (m.delta > 0.0) {
			acceleration = (speed - previous_speed) / m.delta;
		}
		previous_speed = speed;
		double target = m.run_amount * speed_lean * direction + m.move_amount * speed_lean * 0.3 * direction + acceleration / 100.0 * acceleration_lean * (1.0 - m.air_amount);
		target = within(target, -max_lean, max_lean);
		const double lean = spring.update(m.delta, target) * m.facing * weight;
		m.rotations[spine] += lean;
		m.rotations[head] += -lean * head_counter;
	}
};

struct KeyPose {
	struct Turn {
		int bone;
		double amount;
	};
	struct Shift {
		int foot;
		Vector2 amount;
	};
	bool is_there = false;
	std::vector<Turn> turns, pitches;
	std::vector<Shift> shifts;

	void read(Motion &m, Object *from) {
		is_there = from != nullptr;
		if (!is_there) {
			return;
		}
		const Dictionary rotations = from->get(StringName("bone_rotations"));
		const Array bones = rotations.keys();
		for (int index = 0; index < bones.size(); index++) {
			turns.push_back({ m.place_of(bones[index]), rotations[bones[index]] });
		}
		const Dictionary offsets = from->get(StringName("foot_offsets"));
		const Array moved = offsets.keys();
		for (int index = 0; index < moved.size(); index++) {
			shifts.push_back({ m.place_of(moved[index]), offsets[moved[index]] });
		}
		const Dictionary pitched = from->get(StringName("foot_pitches"));
		const Array feet = pitched.keys();
		for (int index = 0; index < feet.size(); index++) {
			pitches.push_back({ m.place_of(feet[index]), pitched[feet[index]] });
		}
	}
	void apply_to(Motion &m, double amount, double spread) const {
		if (!is_there || amount <= 0.0) {
			return;
		}
		for (const Turn &turn : turns) {
			m.rotations[turn.bone] += turn.amount * DEGREE * amount;
		}
		for (const Shift &shift : shifts) {
			FootTarget &target = m.feet[shift.foot];
			if (target.is_there) {
				const Vector2 offset = times(shift.amount, amount);
				target.ground.x = (real_t)(target.ground.x + offset.x * spread);
				target.lift -= offset.y;
			}
		}
		for (const Turn &pitch : pitches) {
			if (m.feet[pitch.bone].is_there) {
				m.feet[pitch.bone].pitch += pitch.amount * DEGREE * amount;
			}
		}
	}
};

struct AirPose : Layer {
	KeyPose rise, top, fall;
	double full_speed = 1.0, leap_spread = 1.0, smoothing = 1.0;
	Ref<Curve> blend_curve;
	Spring direction;
	bool has_direction = false;

	void read(Motion &m, Object *from) override {
		rise.read(m, thing(from, "rise_pose"));
		top.read(m, thing(from, "top_pose"));
		fall.read(m, thing(from, "fall_pose"));
		full_speed = number(from, "full_pose_speed");
		leap_spread = number(from, "leap_spread");
		smoothing = number(from, "smoothing");
		blend_curve = from->get(StringName("blend_curve"));
	}
	void reset() override { has_direction = false; }
	void apply(Motion &m) override {
		if (!m.on_floor) {
			const double vertical = m.rig_velocity.y;
			double blend = within(std::fabs(vertical) / full_speed, 0.0, 1.0);
			if (blend_curve.is_valid()) {
				blend = blend_curve->sample_baked((real_t)blend);
			}
			const double target = blend * sign(vertical);
			if (!has_direction) {
				direction = Spring(smoothing / PI, 1.0, 0.0, target);
				has_direction = true;
			}
			direction.configure(smoothing / PI, 1.0, 0.0);
			direction.update(m.delta, target);
		}
		const double amount = m.air_amount * weight;
		if (amount <= 0.001 || !has_direction) {
			return;
		}
		const double spread = mix(1.0, leap_spread, m.run_amount);
		const double way = within(direction.value, -1.0, 1.0);
		rise.apply_to(m, most(-way, 0.0) * amount, spread);
		top.apply_to(m, (1.0 - std::fabs(way)) * amount, spread);
		fall.apply_to(m, most(way, 0.0) * amount, spread);
	}
};

struct WeaponHold : Layer {
	int near_forearm = -1, far_forearm = -1, item = -1, spine = -1, head = -1, hips = -1;

	void read(Motion &m, Object *from) override {
		near_forearm = bone(m, from, "near_forearm");
		far_forearm = bone(m, from, "far_forearm");
		item = bone(m, from, "item_bone");
		spine = bone(m, from, "spine_bone");
		head = bone(m, from, "head_bone");
		hips = bone(m, from, "hips_bone");
	}
	static double sum(const Motion &m, const float *shares, double Hold::*field) {
		double found = 0.0;
		for (int index = 0; index < 4; index++) {
			if (shares[index] != 0.0f) {
				found += m.holds[index].*field * shares[index];
			}
		}
		return found;
	}
	void apply(Motion &m) override {
		if (!m.has_weapon || !m.has_weapon_holds || weight <= 0.0) {
			return;
		}
		float shares[4];
		m.get_shares(shares);
		const double unit = m.leg_length / 100.0;
		// The stance.
		const double standing = shares[0] * weight;
		m.offsets[hips] += vec(0.0, m.holds[0].crouch * unit * standing);
		for (FootTarget &foot : m.feet) {
			if (foot.has_stance) {
				const Vector2 apart = vec(sign(foot.standing.x) * m.holds[0].stance * 0.5 * unit, 0.0);
				foot.standing += times(apart, weight);
				if (foot.is_there) {
					foot.ground += times(apart, standing);
				}
			}
		}
		const double lean = sum(m, shares, &Hold::torso) * DEGREE * weight;
		m.rotations[spine] += lean;
		m.rotations[head] += -lean;
		double turn = sum(m, shares, &Hold::chest_turn);
		for (int forearm : { near_forearm, far_forearm }) {
			if (m.is_bone(forearm)) {
				const int upper = m.bones[forearm].parent;
				const double shift = m.shoulder_shift(upper, turn);
				if (upper >= 0) {
					m.offsets[upper] += vec(shift * weight, 0.0);
				}
				turn = -turn;
			}
		}
		// The arm and the weapon.
		const Vector2 grip = m.is_bone(item) ? m.bones[item].rest_position : Vector2();
		const Arm arm = m.read_arm(near_forearm, grip);
		if (!arm.is_there) {
			return;
		}
		const Vector2 rest = m.read_arm(near_forearm, grip, true).polar();
		const Vector2 now = arm.polar();
		Vector2 target;
		for (int index = 0; index < 4; index++) {
			const Hold &known = m.holds[index];
			const Vector2 hold = vec(known.arm.x * DEGREE, known.arm.y / 100.0);
			target += times(hold + times(now - rest, known.arm_swing), shares[index]);
		}
		target.y = (real_t)within(target.y, 0.3, 1.0);
		target = between(now, target, weight);
		m.reach(arm, arm.point_at(target.x, target.y));
		Held held;
		held.is_there = true;
		held.angle = sum(m, shares, &Hold::weapon_angle) * DEGREE;
		held.roll = sum(m, shares, &Hold::weapon_roll) * DEGREE;
		held.slide = sum(m, shares, &Hold::weapon_slide) * unit;
		held.far_hand = sum(m, shares, &Hold::far_hand) * weight;
		held.far_grip = sum(m, shares, &Hold::far_grip) * unit;
		held.angle += ((double)now.x - (double)rest.x) * sum(m, shares, &Hold::arm_swing) * 0.6;
		m.held = held;
	}
};

struct Action : Layer {
	int hips = -1, spine = -1, head = -1, near_forearm = -1, far_forearm = -1, near_foot = -1, far_foot = -1, item = -1;
	double max_aim_up = 0.0, max_aim_down = 0.0, max_aim_down_standing = 0.0, max_aim_bend = 0.0, aim_torso = 0.0;
	double slope = 0.0, guard_time = 0.0;
	Spring aim = Spring(4.0, 1.0, 0.0);

	void read(Motion &m, Object *from) override {
		hips = bone(m, from, "hips_bone");
		spine = bone(m, from, "spine_bone");
		head = bone(m, from, "head_bone");
		near_forearm = bone(m, from, "near_forearm");
		far_forearm = bone(m, from, "far_forearm");
		near_foot = bone(m, from, "near_foot");
		far_foot = bone(m, from, "far_foot");
		item = bone(m, from, "item_bone");
		max_aim_up = number(from, "max_aim_up");
		max_aim_down = number(from, "max_aim_down");
		max_aim_down_standing = number(from, "max_aim_down_standing");
		max_aim_bend = number(from, "max_aim_bend");
		aim_torso = number(from, "aim_torso");
	}
	void reset() override {
		slope = 0.0;
		guard_time = 0.0;
		aim = Spring(4.0, 1.0, 0.0);
	}
	double find_aim(const Motion &m) const {
		const Vector2 eye = vec(0.0, -1.45 * m.leg_length);
		const double lowest = mix(max_aim_down_standing, max_aim_down, m.air_amount);
		if (!m.clip.is_there) {
			return 0.0;
		}
		double found = within(m.angle_to_target(eye), -max_aim_up, lowest);
		if (m.clip.strikes()) {
			found *= mix(0.25, 1.0, smooth(0.0, m.clip.strike_from, m.time));
		} else {
			found *= smooth(0.0, 0.3, guard_time);
		}
		return found * m.clip.aim_share;
	}
	void apply(Motion &m) override {
		const Clip &clip = m.clip;
		const double under = m.has_ground ? m.ground.slope_underfoot() : 0.0;
		slope = mix_angle(slope, under, 1.0 - std::exp(-16.0 * m.delta));
		guard_time = clip.is_there && !clip.strikes() ? guard_time + m.delta : 0.0;
		const double aimed = aim.update(m.delta, find_aim(m));
		if (!clip.is_there) {
			return;
		}
		m.aim_turn = clip.aim_share > 0.0 ? aimed : 0.0;
		const double leg_aim = clip.aims_leg ? m.aim_turn : 0.0;
		m.aim_turn -= leg_aim;
		const double amount = m.clip_weight * weight;
		if (amount <= 0.0) {
			return;
		}
		double legs = 0.0;
		if (clip.legs == ALWAYS) {
			legs = clip.leaves_ground || clip.works_in_air ? 1.0 : 1.0 - m.air_amount;
		} else if (clip.legs == STANDING) {
			legs = (1.0 - m.move_amount) * (1.0 - m.air_amount);
		}
		legs *= amount;
		move_body(m, amount, legs);
		if (legs > 0.0) {
			move_foot(m, near_foot, NEAR_FOOT_X, legs, leg_aim);
			move_foot(m, far_foot, FAR_FOOT_X, legs, leg_aim);
		}
		move_arm(m, far_forearm, FAR_ARM_ANGLE, amount);
		if (clip.keeps_hold) {
			if (m.held.is_there) {
				m.held.far_hand *= mix(1.0, m.at(FAR_HAND_ON_WEAPON), amount);
			}
		} else {
			move_arm(m, near_forearm, NEAR_ARM_ANGLE, amount);
			move_weapon(m, amount);
		}
		if (clip.follows_slope) {
			const double low = smooth(6.0, 45.0, m.at(HIPS_Y));
			m.ground_tilt = slope * low * amount * (1.0 - m.air_amount);
		}
		m.far_arm_in_front = clip.far_arm_in_front && amount > 0.5;
		m.spin = m.at(SPIN) * DEGREE;
		if (amount < 1.0) {
			m.spin = wrapped(m.spin, -PI, PI) * amount;
		}
	}
	void shift_joint(Motion &m, int joint, double shift, double amount) {
		if (joint >= 0) {
			m.offsets[joint] = between(m.offsets[joint], vec(shift, 0.0), amount);
		}
	}
	static int parent_of(const Motion &m, int bone) { return m.is_bone(bone) ? m.bones[bone].parent : -1; }
	void move_body(Motion &m, double amount, double legs) {
		const double unit = m.leg_length / 100.0;
		m.offsets[hips] = between(m.offsets[hips], times(m.pair(HIPS_X), unit), legs);
		const double torso = m.at(TORSO) * DEGREE;
		const double bent = torso + within(m.aim_turn * aim_torso, -max_aim_bend, max_aim_bend);
		m.rotations[spine] = mix(m.rotations[spine], bent, amount);
		const double nod = m.at(HEAD) * DEGREE - torso;
		m.rotations[head] = mix(m.rotations[head], nod, amount);
		double chest = m.at(CHEST_TURN);
		const double pelvis = m.at(HIPS_TURN) * 0.12 * m.leg_length;
		for (int forearm : { near_forearm, far_forearm }) {
			const int joint = parent_of(m, forearm);
			shift_joint(m, joint, m.shoulder_shift(joint, chest), amount);
			chest = -chest;
		}
		const int near_shin = parent_of(m, near_foot);
		const int far_shin = parent_of(m, far_foot);
		if (near_shin >= 0 && far_shin >= 0) {
			shift_joint(m, m.bones[near_shin].parent, pelvis, legs);
			shift_joint(m, m.bones[far_shin].parent, -pelvis, legs);
		}
		if (m.is_bone(hips)) {
			m.spin_center = m.bones[hips].rest_position + m.offsets[hips] + vec(0.0, -16.0 * unit);
		}
	}
	void move_foot(Motion &m, int foot, int channel, double amount, double aimed) {
		FootTarget &target = m.feet[foot];
		if (!target.is_there || !target.has_stance) {
			return;
		}
		Vector2 place = m.pair(channel) - m.moved;
		const double lifted = smooth(8.0, 36.0, -place.y);
		double pitch = m.at(channel + 2) * DEGREE;
		if (aimed != 0.0) {
			const Vector2 hip = Vector2(0, -100);
			const double turn = aimed * smooth(0.0, 90.0, -place.y);
			place = hip + turned(place - hip, turn);
			pitch += turn;
		}
		place = times(place, m.leg_length / 100.0);
		const Vector2 stance = between(target.standing, target.rest, lifted);
		target.ground = between(target.ground, stance + Vector2(place.x, 0), amount);
		target.lift = mix(target.lift, -place.y, amount);
		target.pitch = mix(target.pitch, pitch, amount);
	}
	void move_arm(Motion &m, int forearm, int channel, double amount) {
		Vector2 grip;
		if (forearm == near_forearm && m.is_bone(item)) {
			grip = m.bones[item].rest_position;
		}
		Arm arm = m.read_arm(forearm, grip);
		if (!arm.is_there) {
			return;
		}
		Vector2 now = arm.polar();
		Vector2 target;
		if (m.clip.handholds) {
			const int hold = channel == FAR_ARM_ANGLE ? FAR_HANDHOLD_X : NEAR_HANDHOLD_X;
			const Vector2 place = times(m.pair(hold) - m.moved, m.leg_length / 100.0);
			if (amount >= 1.0) {
				m.reach(arm, place);
				return;
			}
			arm.hand = place;
			target = arm.polar();
		} else {
			target = m.pair(channel);
			target = vec(target.x * DEGREE, within(target.y / 100.0, 0.25, 1.0));
			target = aim_arm(m, target, forearm == far_forearm);
		}
		now = between(now, target, amount);
		m.reach(arm, arm.point_at(now.x, now.y));
	}
	Vector2 aim_arm(const Motion &m, const Vector2 &place, bool is_far) const {
		const double turn = m.aim_turn;
		if (turn == 0.0 || (is_far && m.has_shield && !m.clip.moves_shield)) {
			return place;
		}
		static const Vector2 RANGE = vec(-75.0 * DEGREE, 200.0 * DEGREE);
		const double lowest = least(place.x, RANGE.x);
		const double highest = most(place.x, RANGE.y);
		double reach = place.y;
		if (!m.clip.strikes()) {
			reach = mix(reach, most(reach, 0.85), std::sin(turn) * std::sin(turn));
		}
		return vec(within(place.x - turn, lowest, highest), reach);
	}
	void move_weapon(Motion &m, double amount) {
		if (!m.is_bone(item)) {
			return;
		}
		const double unit = m.leg_length / 100.0;
		m.held.is_there = true;
		Held &held = m.held;
		double angle = m.at(WEAPON_ANGLE) * DEGREE;
		if (m.is_leaving) {
			held.angle += std::round((angle - held.angle) / TAU) * TAU;
		}
		angle -= m.aim_turn;
		held.angle = mix(held.angle, angle, amount);
		held.roll = mix(held.roll, m.at(WEAPON_ROLL) * DEGREE, amount);
		held.tilt = mix(held.tilt, m.at(WEAPON_TILT) * DEGREE, amount);
		held.slide = mix(held.slide, m.at(WEAPON_SLIDE) * unit, amount);
		held.far_hand = mix(held.far_hand, m.at(FAR_HAND_ON_WEAPON), amount);
		held.far_grip = mix(held.far_grip, m.at(FAR_GRIP) * unit, amount);
		held.stowed = m.clip.stows_weapon ? amount : 0.0;
		held.firmness = amount;
	}
};

struct Recoil : Layer {
	int spine = -1, forearm = -1, item = -1;

	void read(Motion &m, Object *from) override {
		spine = bone(m, from, "spine_bone");
		forearm = bone(m, from, "forearm");
		item = bone(m, from, "item_bone");
	}
	void apply(Motion &m) override {
		if (m.recoil_rests || !m.is_bone(item)) {
			return;
		}
		const Vector2 grip = m.bones[item].rest_position;
		Vector2 moved = m.recoil_shift;
		if (m.held.is_there) {
			const double before = m.held.angle;
			const double turn = stay_above_ground(m, grip);
			m.held.angle += turn;
			const double angle = before + turn * 0.5;
			moved += times(times(vec(std::cos(angle), -std::sin(angle)), turn), 5.0);
		}
		Arm arm = m.read_arm(forearm, grip);
		if (!arm.is_there) {
			return;
		}
		const Vector2 hand = arm.hand + moved;
		if (m.is_bone(spine)) {
			m.rotations[spine] += within(moved.x * 0.014, -0.22, 0.22);
			arm = m.read_arm(forearm, grip);
		}
		m.reach(arm, hand);
	}
	double stay_above_ground(const Motion &m, const Vector2 &grip) const {
		const Arm arm = m.read_arm(forearm, grip);
		const double length = long_is(m.bones[item].tip) * std::cos(m.held.tilt);
		if (!arm.is_there || arm.hand.y + length <= 0.0) {
			return m.recoil_turn;
		}
		const double from = wrapped(m.held.angle, -PI, PI);
		const double side = from >= 0.0 ? 1.0 : -1.0;
		const double nearest = least(from * side, 0.3);
		return most(m.recoil_turn * side, nearest - from * side) * side;
	}
};

struct Footing : Layer {
	struct Foot {
		double x = 0.0, lift = 0.0, pitch = 0.0;
		double done = -1.0, takes = 0.0, from = 0.0, from_lift = 0.0, from_pitch = 0.0, goal = 0.0, height = 0.0;
		double begun = -1.0, ends = -1.0;
		bool is_down() const { return done < 0.0; }
		bool is_drawn() const { return done >= 0.0 && ends >= 0.0; }
	};
	static constexpr double STEP_LEAST = 0.13, STEP_MOST = 0.24;
	// The near and the far foot.
	int names[2] = { -1, -1 };

	Clip clip;
	double time = 0.0;
	Drawing drawing;
	bool is_on = false;
	Foot feet[2];
	double body_x = 0.0;
	double facing = 0.0;
	double down = 0.0;
	double flow = 0.0;
	Vector3 off[2];

	void read(Motion &m, Object *from) override {
		names[0] = bone(m, from, "near_foot");
		names[1] = bone(m, from, "far_foot");
	}
	void reset() override {
		clip = Clip();
		time = 0.0;
		drawing = Drawing();
		is_on = false;
		feet[0] = Foot();
		feet[1] = Foot();
		body_x = 0.0;
		facing = 0.0;
		down = 0.0;
		flow = 0.0;
		off[0] = Vector3();
		off[1] = Vector3();
	}
	static double follow(double from, double to, double speed, double delta) { return mix(from, to, 1.0 - std::exp(-speed * delta)); }
	static double scale_of(const Motion &m) { return most(std::fabs((double)m.rig_to_world.get_scale().x), 0.001); }
	static int channel_of(int foot) { return foot == 0 ? NEAR_FOOT_X : FAR_FOOT_X; }

	void apply(Motion &m) override {
		if (!m.feet[names[0]].is_there || !m.feet[names[1]].is_there) {
			return;
		}
		const double way = follow_body(m);
		const bool is_new = m.clip.serial != clip.serial || m.time < time;
		const bool is_held = m.clip.is_there && !is_new && m.time == time;
		const bool hangs = is_held && m.clip.strikes() && m.time >= m.clip.strike_from;
		down = mix(down, hangs ? 1.0 : 0.0, 1.0 - std::exp(-16.0 * m.delta));
		time = m.clip.is_there ? m.time : 0.0;
		if (is_new) {
			clip = m.clip;
			drawing = m.drawing;
		}
		if (leads_feet(m)) {
			if (!is_on || is_new) {
				take_over();
			}
			if (!is_held) {
				walk(m, way / most(m.delta, 0.001));
			}
			put_feet(m);
			if (!m.clip.is_there && is_at_rest(m)) {
				let_go(m);
			}
		} else {
			if (is_on) {
				let_go(m);
			}
			flow_over(m);
		}
		if (!is_on) {
			for (int name = 0; name < 2; name++) {
				copy_target(m, name);
			}
		}
	}
	void copy_target(const Motion &m, int name) {
		const FootTarget &target = m.feet[names[name]];
		feet[name].x = body_x + target.ground.x;
		feet[name].lift = target.lift;
		feet[name].pitch = target.pitch;
	}
	double follow_body(const Motion &m) {
		const double now = m.rig_to_world.get_origin().x * m.facing / scale_of(m);
		double way = now - body_x;
		if (facing != m.facing || std::fabs(way) > 0.8 * m.leg_length) {
			way = 0.0;
			is_on = false;
			flow = 0.0;
		}
		body_x = now;
		facing = m.facing;
		return way;
	}
	bool leads_feet(const Motion &m) const {
		if (!m.on_floor) {
			return false;
		}
		if (drawing.is_there) {
			return true;
		}
		const bool stays = !clip.is_there || clip.kind == DEFENSE;
		return is_on && stays && m.move_amount < 0.35;
	}
	void take_over() {
		is_on = true;
		flow = 0.0;
		for (Foot &foot : feet) {
			if (foot.lift > 0.5 || foot.is_drawn()) {
				start_step(foot, foot.x, 0.0);
			}
		}
	}
	static void start_step(Foot &foot, double goal, double leg) {
		const double way = leg > 0.0 ? std::fabs(goal - foot.x) / most(leg, 1.0) * 100.0 : 0.0;
		foot.done = 0.0;
		foot.begun = -1.0;
		foot.ends = -1.0;
		foot.from = foot.x;
		foot.from_lift = foot.lift;
		foot.from_pitch = foot.pitch;
		foot.goal = goal;
		static const Vector2 TIMES = vec(STEP_LEAST, STEP_MOST);
		foot.takes = within(way * 0.0024, TIMES.x, TIMES.y);
		foot.height = within(way * 0.16, 4.0, 14.0) * leg / 100.0;
	}
	// The shortest time of a step, as the script has it in a vector.
	static double shortest() { return (float)STEP_LEAST; }
	bool is_kicking(const Motion &m, int foot) const {
		if (!m.clip.is_there) {
			return false;
		}
		const bool is_striker = (m.clip.strikes_with == WITH_NEAR_FOOT && foot == 0) || (m.clip.strikes_with == WITH_FAR_FOOT && foot == 1);
		return is_striker && m.time <= m.clip.strike_to;
	}
	bool is_over(double at) const { return at >= (clip.next_from > 0.0 ? clip.next_from : clip.lead_out); }
	bool is_swinging() const {
		if (!clip.is_there || !clip.strikes()) {
			return false;
		}
		return time > clip.strike_from - (float)0.06 && time < clip.strike_to + (float)0.1;
	}
	void walk(Motion &m, double speed) {
		const double leg = m.leg_length;
		for (int name = 0; name < 2; name++) {
			Foot &foot = feet[name];
			if (is_kicking(m, name)) {
				copy_target(m, name);
				foot.done = -1.0;
				continue;
			}
			begin_drawn_step(foot, name);
			if (foot.is_drawn()) {
				go_on_as_drawn(m, foot, name, speed);
			} else if (!foot.is_down()) {
				go_on(m, foot, name, speed);
			} else {
				foot.lift = 0.0;
				foot.pitch = follow(foot.pitch, m.feet[names[name]].pitch, 24.0, m.delta);
			}
		}
		choose_step(m, speed);
		const double slips = is_swinging() ? NEVER : 1.5 * leg / 100.0;
		for (int name = 0; name < 2; name++) {
			Foot &foot = feet[name];
			if (!foot.is_down() || is_kicking(m, name)) {
				continue;
			}
			const double beyond = out_of_reach(m, name, foot.x - body_x, foot);
			const Foot &other = feet[1 - name];
			const bool is_free = other.is_down() || (!other.is_drawn() && other.done > 0.3);
			if (std::fabs(beyond) > slips && is_free) {
				const double goal = find_goal(m, name, shortest(), speed);
				start_step(foot, goal, leg);
				foot.takes = shortest();
			} else {
				foot.x -= beyond;
			}
		}
	}
	void begin_drawn_step(Foot &foot, int name) {
		if (!drawing.is_there || !foot.is_down() || is_over(time)) {
			return;
		}
		for (const Vector2 &span : drawing.steps[name]) {
			if (time >= span.x && time < span.y - 0.03) {
				foot.done = 0.0;
				foot.begun = time;
				foot.ends = span.y;
				foot.from = foot.x;
				foot.from_lift = foot.lift;
				foot.goal = foot.x;
				return;
			}
		}
	}
	void go_on_as_drawn(Motion &m, Foot &foot, int name, double speed) {
		const int channel = channel_of(name);
		const double share = (time - foot.begun) / (foot.ends - foot.begun);
		if (share >= 1.0) {
			foot.x = foot.goal;
			foot.lift = 0.0;
			foot.done = -1.0;
			foot.ends = -1.0;
			return;
		}
		const double start = drawing.sample(channel, foot.begun);
		const double whole = drawing.sample(channel, foot.ends) - start;
		double done = smooth(0.0, 1.0, share);
		if (std::fabs(whole) > 8.0) {
			const double drawn = (drawing.sample(channel, time) - start) / whole;
			done = mix(within(drawn, 0.0, 1.0), 1.0, smooth(0.85, 1.0, share));
		}
		foot.done = most(foot.done, done);
		const double goal = find_goal(m, name, foot.ends - time, speed);
		foot.goal = share < 0.05 ? goal : follow(foot.goal, goal, 22.0, m.delta);
		foot.x = mix(foot.from, foot.goal, foot.done);
		const double up = -drawing.sample(channel + 1, time) * m.leg_length / 100.0;
		foot.lift = most(up, 0.0) + foot.from_lift * std::pow(1.0 - share, 3.0);
		foot.pitch = follow(foot.pitch, m.feet[names[name]].pitch, 24.0, m.delta);
	}
	void go_on(Motion &m, Foot &foot, int name, double speed) {
		foot.done += m.delta / foot.takes;
		if (foot.done >= 1.0) {
			foot.x = foot.goal;
			foot.lift = 0.0;
			foot.done = -1.0;
			return;
		}
		const double left = (1.0 - foot.done) * foot.takes;
		const double goal = find_goal(m, name, left, speed);
		foot.goal = follow(foot.goal, goal, 22.0, m.delta);
		double way = smooth(0.0, 0.94, foot.done);
		if (foot.from_lift > 0.5) {
			way = 1.0 - std::pow(1.0 - foot.done, 2.0);
		}
		foot.x = mix(foot.from, foot.goal, way);
		foot.lift = std::sin(foot.done * PI) * foot.height + foot.from_lift * std::pow(1.0 - foot.done, 2.0);
		const double forward = sign(foot.goal - foot.from);
		double turn = std::sin(within(foot.done * 1.6, 0.0, 1.0) * PI) * 0.42;
		turn -= std::sin(within(foot.done * 2.0 - 1.0, 0.0, 1.0) * PI) * 0.2;
		const double size = least(foot.height / (14.0 * m.leg_length / 100.0), 1.0);
		turn *= size * (forward >= 0.0 ? 1.0 : 0.6);
		foot.pitch = turn + foot.from_pitch * std::pow(1.0 - foot.done, 3.0);
	}
	bool steps_soon(int name) const {
		if (!drawing.is_there || is_over(time)) {
			return false;
		}
		for (const Vector2 &span : drawing.steps[name]) {
			if (span.x > time && span.x < time + 0.12) {
				return true;
			}
		}
		return false;
	}
	double allowed_off() const {
		if (!drawing.is_there || is_over(time)) {
			return 5.0;
		}
		return is_swinging() ? 60.0 : 17.0;
	}
	void choose_step(Motion &m, double speed) {
		const double unit = m.leg_length / 100.0;
		double furthest = 0.0;
		int chosen = -1;
		double goal = 0.0;
		for (int name = 0; name < 2; name++) {
			const Foot &foot = feet[name];
			const Foot &other = feet[1 - name];
			if (!foot.is_down() || is_kicking(m, name)) {
				continue;
			}
			if (steps_soon(0) || steps_soon(1)) {
				continue;
			}
			if (!other.is_down() && (other.is_drawn() || other.done < 0.8)) {
				continue;
			}
			const double place = find_goal(m, name, shortest(), speed);
			const double away = std::fabs(place - foot.x) / unit;
			if (away > allowed_off() && away > furthest) {
				furthest = away;
				chosen = name;
				goal = place;
			}
		}
		if (chosen >= 0) {
			start_step(feet[chosen], goal, m.leg_length);
		}
	}
	double find_goal(const Motion &m, int name, double later, double speed) const {
		const double unit = m.leg_length / 100.0;
		const FootTarget &target = m.feet[names[name]];
		if (!drawing.is_there) {
			return body_x + target.ground.x;
		}
		double body = body_x;
		const double then = time + later;
		double steps_in = drawing.sample(TRAVEL_X, then);
		steps_in = (steps_in - drawing.sample(TRAVEL_X, time)) * unit;
		if (m.room_ahead != NEVER) {
			steps_in = least(steps_in, most(m.room_ahead / scale_of(m), 0.0));
		}
		double runs = speed - m.clip_velocity.x;
		if (std::fabs(runs) < 25.0 * unit) {
			runs = 0.0;
		}
		body += steps_in + runs * (least(later, 0.09) + 0.02);
		const double stance = target.standing.x;
		if (is_over(then)) {
			return body + stance;
		}
		double ahead = drawing.sample(channel_of(name), then);
		ahead -= drawing.sample(TRAVEL_X, then);
		return body + stance + ahead * unit;
	}
	double heel_way(const Motion &m, int name, const Foot &foot) const {
		return long_is(m.bones[names[name]].tip) * (1.0 - std::cos(most(foot.pitch, 0.0)));
	}
	void put_feet(Motion &m) {
		for (int name = 0; name < 2; name++) {
			const Foot &foot = feet[name];
			FootTarget &target = m.feet[names[name]];
			target.ground.x = (real_t)(foot.x - body_x + heel_way(m, name, foot));
			const double heel = long_is(m.bones[names[name]].tip) * 0.5;
			target.lift = (foot.lift + most(-std::sin(foot.pitch), 0.0) * heel) * (1.0 - down);
			target.pitch = foot.pitch * (1.0 - down);
		}
	}
	bool is_at_rest(const Motion &m) const {
		const double furthest = 5.0 * m.leg_length / 100.0;
		for (int name = 0; name < 2; name++) {
			const double place = body_x + m.feet[names[name]].standing.x;
			if (!feet[name].is_down() || std::fabs(feet[name].x - place) > furthest) {
				return false;
			}
		}
		return true;
	}
	void let_go(const Motion &m) {
		is_on = false;
		flow = 1.0;
		for (int name = 0; name < 2; name++) {
			Foot &foot = feet[name];
			const FootTarget &target = m.feet[names[name]];
			foot.done = -1.0;
			foot.ends = -1.0;
			off[name] = Vector3((real_t)(foot.x - body_x), (real_t)foot.lift, (real_t)foot.pitch) - Vector3(target.ground.x, (real_t)target.lift, (real_t)target.pitch);
		}
	}
	void flow_over(Motion &m) {
		if (flow <= 0.0) {
			return;
		}
		flow = most(flow - m.delta / 0.24, 0.0);
		const double left = smooth(0.0, 1.0, flow);
		for (int name = 0; name < 2; name++) {
			const Vector3 away = off[name] * (real_t)left;
			FootTarget &target = m.feet[names[name]];
			target.ground.x = (real_t)((double)target.ground.x + (double)away.x);
			target.pitch += away.z;
			const double arc = std::sin(flow * PI) * std::fabs((double)off[name].x) * 0.16;
			target.lift = most(target.lift + away.y, least(arc, 14.0 * m.leg_length / 100.0));
		}
	}
	double out_of_reach(const Motion &m, int name, double place, const Foot &foot) const {
		const Bone &ankle = m.bones[names[name]];
		if (ankle.parent < 0 || m.is_root(ankle.parent)) {
			return 0.0;
		}
		const Bone &shin = m.bones[ankle.parent];
		const Vector2 hip = m.whole(shin.parent).get_origin();
		const double toe_room = long_is(ankle.tip) * most(std::sin(foot.pitch), 0.0);
		const double below = m.feet[names[name]].ground.y - foot.lift - toe_room - hip.y;
		const double reach = (long_is(shin.rest_position) + long_is(ankle.rest_position)) * 0.975;
		if (std::fabs(below) >= reach) {
			return 0.0;
		}
		const double furthest = most(std::sqrt(reach * reach - below * below), 0.4 * reach);
		const double ahead = place + heel_way(m, name, foot) - hip.x;
		return ahead - within(ahead, -furthest, furthest);
	}
};

struct Turning : Layer {
	enum { SPINE, ARMS, FEET = 7, HELD = 11, KEYS = 12 };
	enum { ANGLE, REACH, SHOULDER };
	struct Numbers {
		double value[KEYS] = {};
		bool has[KEYS] = {};
		void set(int key, double amount) {
			value[key] = amount;
			has[key] = true;
		}
	};
	double duration = 0.2, dip = 0.0, step_height = 0.0, lean = 0.0, weapon_tilt = 0.0, follow_through = 0.0;
	int hips = -1, spine = -1, head = -1, item = -1;
	std::vector<int> forearms, feet;

	double time = NEVER;
	bool has_last = false;
	Numbers last, gap;
	double free = 0.0;

	void read(Motion &m, Object *from) override {
		duration = number(from, "duration");
		dip = number(from, "dip");
		step_height = number(from, "step_height");
		lean = number(from, "lean");
		weapon_tilt = number(from, "weapon_tilt");
		follow_through = number(from, "follow_through");
		hips = bone(m, from, "hips_bone");
		spine = bone(m, from, "spine_bone");
		head = bone(m, from, "head_bone");
		item = bone(m, from, "item_bone");
		forearms = row(m, from, "forearms");
		feet = row(m, from, "feet");
		forearms.resize(2, -1);
		feet.resize(2, -1);
	}
	void reset() override {
		time = NEVER;
		has_last = false;
		last = Numbers();
		gap = Numbers();
		free = 0.0;
	}
	static bool is_angle(int key) { return key == SPINE || key == HELD || (key < FEET && (key - ARMS) % 3 == ANGLE); }
	static bool is_reach(int key) { return key >= ARMS && key < FEET && (key - ARMS) % 3 == REACH; }
	static bool is_shoulder(int key) { return key >= ARMS && key < FEET && (key - ARMS) % 3 == SHOULDER; }
	double mirrored(int key) const {
		if (key >= FEET && key < HELD) {
			const int place = key - FEET;
			const double before = last.value[FEET + (place + 2) % 4];
			return place % 2 == 0 ? -before : before;
		}
		return is_reach(key) ? last.value[key] : -last.value[key];
	}
	Arm read_arm(const Motion &m, int index) const {
		return m.read_arm(forearms[index], index == 0 && m.is_bone(item) ? m.bones[item].rest_position : Vector2());
	}
	double joint_x(const Motion &m, int index) const {
		const int joint = m.bones[forearms[index]].parent;
		return (double)m.bones[joint].rest_position.x + (double)m.offsets[joint].x;
	}
	void apply(Motion &m) override {
		Numbers now;
		now.set(SPINE, m.rotations[spine]);
		for (int index = 0; index < 2; index++) {
			const Arm arm = read_arm(m, index);
			if (arm.is_there) {
				const Vector2 polar = arm.polar();
				now.set(ARMS + index * 3 + ANGLE, polar.x);
				now.set(ARMS + index * 3 + REACH, polar.y);
				now.set(ARMS + index * 3 + SHOULDER, joint_x(m, index));
			}
			if (feet[index] >= 0 && m.feet[feet[index]].is_there) {
				now.set(FEET + index * 2, m.feet[feet[index]].ground.x);
				now.set(FEET + index * 2 + 1, m.feet[feet[index]].lift);
			}
		}
		if (m.held.is_there) {
			now.set(HELD, m.held.angle);
		}
		time += m.delta;
		const bool is_free = !m.clip.is_there || m.is_leaving;
		if (!is_free) {
			free = most(free - m.delta / 0.06, 0.0);
		}
		if (m.just_turned && has_last) {
			time = m.delta;
			free = is_free ? 1.0 : 0.0;
			gap = Numbers();
			for (int key = 0; key < KEYS; key++) {
				if (now.has[key]) {
					const double away = mirrored(key) - now.value[key];
					gap.set(key, is_angle(key) ? wrapped(away, -PI, PI) : away);
				}
			}
		}
		const double share = time / duration;
		if (share < 1.0) {
			const double amount = weight * most(1.0 - m.clip_weight, free);
			for (int key = 0; key < KEYS; key++) {
				if (now.has[key]) {
					double left = (1.0 - share) * (1.0 - share);
					if (is_shoulder(key)) {
						left *= left;
					}
					now.value[key] += gap.value[key] * left * amount;
				}
			}
			write(m, now, share, amount);
		}
		last = now;
		has_last = true;
	}
	void write(Motion &m, const Numbers &wanted, double share, double amount) {
		const double unit = m.leg_length / 100.0;
		const double middle = std::sin(PI * std::pow(share, 0.8)) * amount;
		const double grounded = 1.0 - m.air_amount;
		m.offsets[hips] += vec(0.0, dip * unit * middle * grounded);
		const double swing = wanted.value[SPINE] - m.rotations[spine] + lean * middle;
		m.rotations[spine] += swing;
		m.rotations[head] += -swing * 0.6;
		for (int index = 0; index < 2; index++) {
			if (!wanted.has[ARMS + index * 3]) {
				continue;
			}
			const double across = wanted.value[ARMS + index * 3 + SHOULDER] - joint_x(m, index);
			m.offsets[m.bones[forearms[index]].parent] += vec(across, 0.0);
			const Arm arm = read_arm(m, index);
			m.reach(arm, arm.point_at(wanted.value[ARMS + index * 3 + ANGLE], wanted.value[ARMS + index * 3 + REACH]));
		}
		for (int index = 0; index < 2; index++) {
			if (feet[index] < 0 || !m.feet[feet[index]].is_there || !wanted.has[FEET + index * 2]) {
				continue;
			}
			FootTarget &target = m.feet[feet[index]];
			const double step = std::sin(PI * within(share * 1.6 - 0.6 * index, 0.0, 1.0));
			target.ground.x = (real_t)mix(target.ground.x, wanted.value[FEET + index * 2], grounded);
			target.lift = mix(target.lift, wanted.value[FEET + index * 2 + 1], grounded);
			target.lift += step * step_height * unit * amount * grounded;
		}
		if (m.held.is_there && wanted.has[HELD]) {
			const double moved = wanted.value[HELD] - m.held.angle;
			m.held.angle += moved;
			m.held.tilt += weapon_tilt * middle * least(std::fabs(moved), 1.0);
			if (share < follow_through) {
				m.held.firmness = most(m.held.firmness, amount);
			}
		}
	}
};

struct Shoulder : Layer {
	std::vector<int> upper_arms;
	double slide = 0.0, lift = 0.0;
	void read(Motion &m, Object *from) override {
		upper_arms = row(m, from, "upper_arms");
		slide = number(from, "slide");
		lift = number(from, "lift");
	}
	void apply(Motion &m) override {
		for (int arm : upper_arms) {
			const double angle = m.rotations[arm];
			const double along = -std::sin(angle) * slide;
			const double up = (1.0 - std::cos(angle)) * lift;
			m.offsets[arm] += times(vec(along, -up), weight);
		}
	}
};

struct SquashStretch : Layer {
	double max_stretch = 0.0, stretch_speed = 1.0, max_squash = 0.0, squash_speed = 1.0, landing_dip = 0.0, landing_fold = 0.0;
	double keep_volume = 0.0, frequency = 1.0, damping = 1.0;
	int spine = -1, head = -1, hips = -1;
	Spring spring;

	void read(Motion &m, Object *from) override {
		max_stretch = number(from, "max_stretch");
		stretch_speed = number(from, "stretch_speed");
		max_squash = number(from, "max_squash");
		squash_speed = number(from, "squash_speed");
		landing_dip = number(from, "landing_dip");
		landing_fold = number(from, "landing_fold");
		keep_volume = number(from, "keep_volume");
		frequency = number(from, "frequency");
		damping = number(from, "damping");
		spine = bone(m, from, "spine_bone");
		head = bone(m, from, "head_bone");
		hips = bone(m, from, "hips_bone");
	}
	void reset() override { spring = Spring(); }
	double kick_per_squash() const {
		const double omega = TAU * most(frequency, 0.001);
		if (damping >= 1.0) {
			return omega * std::exp(1.0);
		}
		const double ringing = std::sqrt(1.0 - damping * damping);
		return omega * std::exp(damping / ringing * std::atan2(ringing, damping));
	}
	void apply(Motion &m) override {
		spring.configure(frequency, damping, 0.0);
		if (m.just_landed) {
			const double impact = m.impact_speed / most(m.rig_scale, 0.001);
			const double squash = max_squash * within(impact / squash_speed, 0.0, 1.0);
			spring.speed += -squash * kick_per_squash();
		}
		double target = 0.0;
		if (!m.on_floor) {
			target = max_stretch * within(std::fabs((double)m.rig_velocity.y) / stretch_speed, 0.0, 1.0);
		}
		const double amount = spring.update(m.delta, target) * weight;
		const double height = most(1.0 + amount, 0.1);
		m.body_scale *= vec(mix(1.0, 1.0 / height, keep_volume), height);
		if (amount < 0.0 && max_squash > 0.0) {
			const double impact = -amount / max_squash;
			m.offsets[hips] += vec(0.0, landing_dip * impact);
			m.rotations[spine] += landing_fold * impact;
			m.rotations[head] += -landing_fold * impact * 0.6;
		}
	}
};

struct LegIK : Layer {
	std::vector<int> feet;
	int hips = -1;
	double max_hip_drop = 0.0, hip_smoothing = 1.0, soft_reach = 0.0, ray_above = 0.0, ray_below = 0.0;
	Vector2 knee_direction;
	bool aligns_feet = true, uses_rays = true;
	int64_t mask = 1;

	struct Contact {
		bool is_there = false;
		Vector3 contact, leftover;
		double place = 0.0;
	};
	double hip_drop = 0.0;
	std::vector<Contact> contacts;

	void read(Motion &m, Object *from) override {
		feet = row(m, from, "feet");
		hips = bone(m, from, "hips_bone");
		max_hip_drop = number(from, "max_hip_drop");
		hip_smoothing = number(from, "hip_smoothing");
		soft_reach = number(from, "soft_reach");
		knee_direction = vector(from, "knee_direction");
		aligns_feet = truth(from, "align_feet_to_ground");
		uses_rays = truth(from, "use_ground_rays");
		ray_above = number(from, "ray_above");
		ray_below = number(from, "ray_below");
		mask = from->get(StringName("ground_mask"));
		contacts.assign(feet.size(), Contact());
	}
	void reset() override {
		hip_drop = 0.0;
		contacts.assign(feet.size(), Contact());
	}
	Vector3 look_for_ground(const Motion &m, const Vector2 &point, const Vector3 &otherwise) const {
		const Transform2D to_world = m.rig_to_world * placed(m.ground_tilt, Vector2());
		const double slope = m.has_ground ? m.ground.slope_underfoot() : 0.0;
		const Vector2 middle = vec(point.x, point.y + point.x * std::tan(slope - m.ground_tilt));
		const double further = std::fabs((double)point.x) * 0.4;
		const Dictionary hit = m.probe.call(to_world.xform(middle + times(Vector2(0, -1), ray_above + further)), to_world.xform(middle + times(Vector2(0, 1), ray_below + further)), mask);
		if (hit.is_empty()) {
			return otherwise;
		}
		const Transform2D to_rig = to_world.affine_inverse();
		const Vector2 spot = to_rig.xform((Vector2)hit["position"]);
		Vector2 normal = to_rig.basis_xform((Vector2)hit["normal"]).normalized();
		if (normal.y > 0.0f) {
			normal = -normal;
		}
		return Vector3(spot.x, spot.y, aligns_feet ? Vector2(0, -1).angle_to(normal) : 0.0f);
	}
	void apply(Motion &m) override {
		const int count = (int)feet.size();
		Vector3 grounds[8];
		bool is_there[8] = {};
		for (int index = 0; index < count && index < 8; index++) {
			const FootTarget &target = m.feet[feet[index]];
			if (!target.is_there) {
				continue;
			}
			is_there[index] = true;
			grounds[index] = Vector3(target.ground.x, target.ground.y, 0);
			if (uses_rays && m.has_probe) {
				Contact &known = contacts[index];
				if (m.on_floor) {
					const Vector3 level = Vector3(target.ground.x, 0, 0);
					remember(known, target.ground.x, look_for_ground(m, target.ground, level) - level, m.delta);
				}
				grounds[index] += (known.contact + known.leftover) * (real_t)(1.0 - m.air_amount);
			}
		}
		double drop = 0.0;
		for (int index = 0; index < count && index < 8; index++) {
			if (is_there[index]) {
				const double lower = (double)grounds[index].y - (double)m.feet[feet[index]].ground.y;
				if (lower > 0.0) {
					drop = most(drop, least(lower, missing_reach(m, feet[index], grounds[index])));
				}
			}
		}
		hip_drop = mix(hip_drop, least(drop, max_hip_drop), 1.0 - std::exp(-hip_smoothing * m.delta));
		m.offsets[hips] += vec(0.0, hip_drop * weight);
		for (int index = 0; index < count && index < 8; index++) {
			if (is_there[index]) {
				const int foot = feet[index];
				const double pitch = m.feet[foot].pitch;
				const double toe_room = long_is(m.bones[foot].tip) * most(std::sin(pitch), 0.0);
				const double lift = m.feet[foot].lift + toe_room;
				solve_leg(m, foot, vec(grounds[index].x, grounds[index].y - lift), grounds[index].z + pitch);
			}
		}
	}
	void remember(Contact &known, double place, const Vector3 &found, double delta) const {
		Vector3 previous = known.is_there ? known.contact : found;
		const double before = known.is_there ? known.place : place;
		previous.y = (real_t)(previous.y + (place - before) * std::tan((double)previous.z));
		known.place = place;
		Vector3 leftover = known.is_there ? known.leftover : Vector3();
		leftover *= (real_t)std::exp(-hip_smoothing * delta);
		if (std::fabs((double)found.y - (double)previous.y) > 2.0 || std::fabs((double)found.z - (double)previous.z) > 0.1) {
			leftover += previous - found;
		}
		known.contact = found;
		known.leftover = leftover;
		known.is_there = true;
	}
	double missing_reach(const Motion &m, int foot, const Vector3 &ground) const {
		const int shin = m.bones[foot].parent;
		if (shin < 0 || m.is_root(shin)) {
			return 0.0;
		}
		const Vector2 hip = m.whole(m.bones[shin].parent).get_origin();
		const double leg_length = long_is(m.bones[shin].rest_position) + long_is(m.bones[foot].rest_position);
		const double ahead = least(std::fabs((double)ground.x - (double)hip.x) / (leg_length * 0.97), 1.0);
		const double reach = leg_length * 0.97 * std::sqrt(1.0 - ahead * ahead);
		return most(ground.y - m.feet[foot].lift - hip.y - reach, 0.0);
	}
	Vector2 within_reach(const Vector2 &to_foot, double leg_length) const {
		const double distance = long_is(to_foot);
		const double folded = leg_length * 0.36;
		const double softness = folded * 0.35;
		const double free = leg_length - soft_reach;
		if (distance < folded + softness) {
			const double wanted = folded + softness * std::exp((distance - folded - softness) / softness);
			return times(to_foot, wanted / most(distance, 0.001));
		}
		if (soft_reach <= 0.0 || distance <= free) {
			return to_foot;
		}
		return times(to_foot, (leg_length - soft_reach * std::exp((free - distance) / soft_reach)) / distance);
	}
	void solve_leg(Motion &m, int foot, Vector2 target, double ground_angle) {
		const int shin_bone = m.bones[foot].parent;
		if (shin_bone < 0 || m.is_root(shin_bone)) {
			return;
		}
		const int thigh_bone = m.bones[shin_bone].parent;
		const Vector2 shin_at = m.bones[shin_bone].rest_position;
		const Vector2 foot_at = m.bones[foot].rest_position;
		const Transform2D thigh = m.whole(thigh_bone);
		const Vector2 hip = thigh.get_origin();
		target = hip + within_reach(target - hip, long_is(shin_at) + long_is(foot_at));
		const Vector2 to_foot = target - hip;
		const Vector2 side = Vector2(to_foot.y, -to_foot.x);
		Vector2 knee = solve_joint(hip, target, long_is(shin_at), long_is(foot_at), knee_direction.x >= 0.0f ? side : -side);
		const double swing = angle_to(Vector2(0, 1), knee - hip);
		const Vector2 limits = knee_direction.x < 0.0f ? Vector2(-THIGH_LIMITS.y, -THIGH_LIMITS.x) : THIGH_LIMITS;
		const double beyond = within_joint(limits, swing) - swing;
		knee = hip + turned(knee - hip, beyond);
		target = hip + turned(target - hip, beyond);
		const double thigh_turn = angle_to(thigh.basis_xform(shin_at), knee - hip) * weight;
		m.rotations[thigh_bone] += thigh_turn;

		Transform2D shin = thigh.rotated_local((real_t)thigh_turn);
		shin *= m.local(shin_bone);
		const double shin_turn = angle_to(shin.basis_xform(foot_at), target - shin.get_origin()) * weight;
		m.rotations[shin_bone] += shin_turn;

		shin = shin.rotated_local((real_t)shin_turn);
		const Transform2D foot_place = shin * m.local(foot);
		const double foot_angle = rotation_of(foot_place);
		const double ankle = angle_between(rotation_of(shin), ground_angle);
		const double wanted = rotation_of(shin) + within_joint(ANKLE_LIMITS, ankle);
		m.rotations[foot] += angle_between(foot_angle, wanted) * weight;
	}
};

struct LookAt : Layer {
	int head = -1, spine = -1;
	double spine_share = 0.0, max_up = 0.0, max_down = 0.0, max_follow = 0.0, follow_share = 0.0, look_ahead = 0.0, frequency = 1.0, damping = 1.0;
	Spring spring;

	void read(Motion &m, Object *from) override {
		head = bone(m, from, "head_bone");
		spine = bone(m, from, "spine_bone");
		spine_share = number(from, "spine_share");
		max_up = number(from, "max_up");
		max_down = number(from, "max_down");
		max_follow = number(from, "max_follow");
		follow_share = number(from, "follow_share");
		look_ahead = number(from, "look_ahead_time");
		frequency = number(from, "frequency");
		damping = number(from, "damping");
	}
	void reset() override { spring = Spring(); }
	void apply(Motion &m) override {
		spring.configure(frequency, damping, 0.0);
		double angle = 0.0;
		if (m.has_look_target) {
			if (max_follow > 0.0) {
				const double wanted = m.angle_to_target(m.whole(head).get_origin()) * follow_share;
				angle = std::tanh(wanted / max_follow) * max_follow;
				if (m.clip.is_there && !m.clip.lets_look) {
					angle *= 1.0 - m.clip_weight;
				}
			}
		} else {
			angle = within(std::atan2(m.rig_velocity.y * look_ahead, 100.0), -max_up, max_down);
		}
		const double look = spring.update(m.delta, angle) * weight;
		m.rotations[spine] += look * spine_share;
		m.rotations[head] += look * (1.0 - spine_share);
	}
};

struct SpringBones : Layer {
	std::vector<int> bones;
	double frequency = 1.0, damping = 1.0, response = 0.0, max_swing = 0.0;
	std::vector<Spring2> springs;

	void read(Motion &m, Object *from) override {
		bones = row(m, from, "bones");
		frequency = number(from, "frequency");
		damping = number(from, "damping");
		response = number(from, "response");
		max_swing = number(from, "max_swing");
		springs.assign(bones.size(), Spring2());
	}
	void reset() override { springs.assign(bones.size(), Spring2()); }
	void apply(Motion &m) override {
		const Vector2 trail = over(times(-m.rig_velocity, damping), PI * most(frequency, 0.001));
		for (int index = 0; index < (int)bones.size(); index++) {
			const int name = bones[index];
			if (!m.is_bone(name)) {
				continue;
			}
			const Vector2 end = m.bones[name].tip;
			const Transform2D transform = m.whole(name);
			const Vector2 tip = transform.xform(end);
			Spring2 &spring = springs[index];
			spring.configure(frequency, damping, response);
			if (!spring.is_set) {
				spring.start(tip);
			}
			Vector2 lag = spring.update(m.delta, tip + trail) - tip;
			const double longest = long_is(end) * std::sin(least(max_swing, 80.0 * DEGREE));
			lag = longest < 0.001 ? Vector2() : times(times(lag.normalized(), longest), std::tanh(long_is(lag) / longest));
			m.aim_bone(name, end, tip + lag - transform.get_origin(), PI, weight);
		}
	}
};

struct ChainPhysics : Layer {
	std::vector<int> chain;
	double gravity = 0.0, drag = 0.0, stiffness = 0.0, max_bend = 0.0, snap_distance = 0.0;
	std::vector<Vector2> points, previous;
	std::vector<float> lengths;

	void read(Motion &m, Object *from) override {
		is_chain = true;
		chain = row(m, from, "chain");
		gravity = number(from, "gravity");
		drag = number(from, "drag");
		stiffness = number(from, "stiffness");
		max_bend = number(from, "max_bend");
		snap_distance = number(from, "snap_distance");
	}
	void reset() override {
		points.clear();
		previous.clear();
		lengths.clear();
	}
	Vector2 next_joint(const Motion &m, int index) const {
		return index + 1 < (int)chain.size() ? m.bones[chain[index + 1]].rest_position : m.bones[chain[index]].tip;
	}
	void apply(Motion &m) override {
		const int count = (int)chain.size();
		if (count == 0) {
			return;
		}
		std::vector<Vector2> shape;
		Transform2D place;
		for (int index = 0; index < count; index++) {
			if (!m.is_bone(chain[index])) {
				return;
			}
			place = index == 0 ? m.whole(chain[0]) : place * m.local(chain[index]);
			shape.push_back(m.rig_to_world.xform(place.get_origin()));
		}
		shape.push_back(m.rig_to_world.xform(place.xform(next_joint(m, count - 1))));
		const int size = count + 1;
		if ((int)points.size() != size || (double)points[0].distance_to(shape[0]) > snap_distance) {
			points = shape;
			previous = shape;
			lengths.resize(count);
			for (int index = 0; index < count; index++) {
				lengths[index] = shape[index].distance_to(shape[index + 1]);
			}
		}
		if (m.just_turned) {
			const Vector2 old_root = points[0];
			const double step_x = m.velocity.x * m.delta;
			for (int index = 0; index < size; index++) {
				points[index] = shape[0] + (points[index] - old_root) * Vector2(-1, 1);
				previous[index] = points[index] - vec(step_x, 0.0);
			}
		}
		step(m, shape);
		const Transform2D to_rig = m.rig_to_world.affine_inverse();
		for (int index = 0; index < count; index++) {
			const Vector2 next = next_joint(m, index);
			const Transform2D transform = m.whole(chain[index]);
			Vector2 target = to_rig.xform(points[index + 1]);
			const Vector2 drawn = transform.basis_xform(next);
			const double bend = angle_to(drawn, target - transform.get_origin());
			if (std::fabs(bend) > max_bend) {
				target = transform.get_origin() + turned(drawn, within(bend, -max_bend, max_bend));
				points[index + 1] = m.rig_to_world.xform(target);
				previous[index + 1] = points[index + 1] - times(m.velocity, m.delta);
			}
			m.aim_bone(chain[index], next, target - transform.get_origin(), max_bend, weight);
		}
	}
	void step(const Motion &m, const std::vector<Vector2> &shape) {
		const Vector2 down = times(Vector2(0, 1), gravity * m.rig_scale);
		points[0] = shape[0];
		previous[0] = shape[0];
		const double frames = m.delta * 60.0;
		const double pull = 1.0 - std::pow(1.0 - within(stiffness, 0.0, 1.0), frames);
		const double keep = std::pow(1.0 - within(drag, 0.0, 1.0), frames);
		const int size = (int)points.size();
		for (int index = 1; index < size; index++) {
			const Vector2 speed = times(points[index] - previous[index], keep);
			previous[index] = points[index];
			const Vector2 moved = points[index] + speed + times(times(down, m.delta), m.delta);
			points[index] = between(moved, shape[index], pull);
		}
		for (int index = 1; index < size; index++) {
			const Vector2 away = points[index] - points[index - 1];
			const Vector2 direction = long_is(away) > 0.0001 ? away.normalized() : Vector2(0, 1);
			points[index] = points[index - 1] + times(direction, lengths[index - 1]);
		}
	}
};

struct Blink : Layer {
	std::vector<int> eyes;
	double min_interval = 1.0, max_interval = 1.0, duration = 0.1, double_chance = 0.0, closed_height = 0.0;
	Ref<RandomNumberGenerator> chance;
	double wait = 1.0;
	double blink_time = -1.0;

	void read(Motion &m, Object *from) override {
		eyes = row(m, from, "eye_bones");
		min_interval = number(from, "min_interval");
		max_interval = number(from, "max_interval");
		duration = number(from, "blink_duration");
		double_chance = number(from, "double_blink_chance");
		closed_height = number(from, "closed_height");
		chance.instantiate();
		chance->randomize();
		reset();
	}
	void reset() override {
		wait = chance->randf_range(min_interval, max_interval);
		blink_time = -1.0;
	}
	void apply(Motion &m) override {
		if (blink_time < 0.0) {
			wait -= m.delta;
			if (wait <= 0.0) {
				blink_time = 0.0;
			}
			return;
		}
		blink_time += m.delta;
		const double progress = blink_time / duration;
		if (progress >= 1.0) {
			blink_time = -1.0;
			wait = chance->randf() < double_chance ? duration : (double)chance->randf_range(min_interval, max_interval);
			return;
		}
		const double closed = std::sin(progress * PI) * weight;
		for (int eye : eyes) {
			m.scales[eye] *= vec(1.0, mix(1.0, closed_height, closed));
		}
	}
};

struct HeldItem : Layer {
	int item = -1, back = -1, far_forearm = -1;
	double idle_angle = 0.0, walk_angle = 0.0, run_angle = 0.0, air_angle = 0.0, steady_arm = 0.0, follow_arm = 0.0, weight_feel = 0.0;
	double frequency = 1.0, damping = 1.0, clearance = 0.0;

	bool has_swing = false;
	Spring swing;
	Vector2 previous_velocity;
	double rest_hand_rotation = 0.0;

	void read(Motion &m, Object *from) override {
		item = bone(m, from, "bone");
		back = bone(m, from, "back_bone");
		far_forearm = bone(m, from, "far_forearm");
		idle_angle = number(from, "idle_angle");
		walk_angle = number(from, "walk_angle");
		run_angle = number(from, "run_angle");
		air_angle = number(from, "air_angle");
		steady_arm = number(from, "steady_arm");
		follow_arm = number(from, "follow_arm");
		weight_feel = number(from, "weight_feel");
		frequency = number(from, "frequency");
		damping = number(from, "damping");
		clearance = number(from, "ground_clearance");
	}
	void reset() override {
		has_swing = false;
		previous_velocity = Vector2();
		rest_hand_rotation = 0.0;
	}
	static Vector2 direction_at(double angle) { return vec(std::sin(angle), std::cos(angle)); }
	static Vector2 keep_off_ground(const Vector2 &direction, const Vector2 &grip, double length, double room) {
		if (length <= 0.0) {
			return direction;
		}
		const double lowest = within((-room - grip.y) / length, -1.0, 1.0);
		if (direction.y <= lowest) {
			return direction;
		}
		const double side = direction.x >= 0.0f ? 1.0 : -1.0;
		return vec(side * std::sqrt(1.0 - lowest * lowest), lowest);
	}
	double thrown(const Motion &m, double length) {
		const Vector2 velocity = m.rig_velocity * vec(m.facing, 1.0);
		Vector2 change = velocity - previous_velocity;
		previous_velocity = velocity;
		change.x = (real_t)(change.x * m.facing);
		const Vector2 way = vec(std::cos(swing.value), -std::sin(swing.value));
		return within(dot(-change, way) / length * weight_feel, -4.0, 4.0);
	}
	void apply(Motion &m) override {
		if (!m.is_bone(item) || long_is(m.bones[item].tip) < 0.001) {
			return;
		}
		if (m.held.is_there) {
			follow_hold(m);
			return;
		}
		const int forearm = m.bones[item].parent;
		const Vector2 end = m.bones[item].tip;
		if (m.is_bone(forearm) && !m.is_root(forearm)) {
			const int upper = m.bones[forearm].parent;
			const double calm = steady_arm * m.run_amount * (1.0 - m.air_amount) * weight;
			m.rotations[upper] += -m.rotations[upper] * calm;
		}
		const Transform2D hand = m.whole(forearm);
		if (!has_swing) {
			rest_hand_rotation = rotation_of(m.whole(forearm, true));
		}
		const Vector2 grip = hand.xform(m.local(item).get_origin());
		const double length = long_is(end);
		const double arm_swing = angle_between(rest_hand_rotation, rotation_of(hand));
		double carry = mix(idle_angle, walk_angle, m.move_amount);
		carry = mix(carry, run_angle, m.run_amount);
		carry = mix(carry, air_angle, m.air_amount);
		carry -= arm_swing * follow_arm;
		if (!has_swing) {
			swing = Spring(frequency, damping, 0.0, carry);
			has_swing = true;
		}
		swing.configure(frequency, damping, 0.0);
		swing.speed += thrown(m, length);
		const double angle = swing.update(m.delta, carry);
		m.aim_bone(item, end, keep_off_ground(direction_at(angle), grip, length, clearance), PI, weight);
	}
	void follow_hold(Motion &m) {
		Held &held = m.held;
		const Vector2 end = m.bones[item].tip;
		if (m.has_shield) {
			held.far_hand = 0.0;
		}
		const double heft = m.has_weapon ? m.heft : 1.0;
		if (!has_swing) {
			swing = Spring(frequency, damping, 0.0, held.angle);
			has_swing = true;
		}
		swing.value += std::round((held.angle - swing.value) / TAU) * TAU;
		swing.configure(frequency * 1.6 / std::sqrt(heft), mix(0.8, damping, weight_feel), 0.0);
		const double length = long_is(end);
		swing.speed += thrown(m, length) * (1.0 - held.firmness);
		const double swung = swing.update(m.delta, held.angle);
		double angle = mix(swung, held.angle, held.firmness);
		if (held.firmness >= 1.0) {
			swing = Spring(frequency, damping, 0.0, held.angle);
		}
		const Transform2D hand = m.whole(m.bones[item].parent);
		const Vector2 held_at = hand.xform(m.local(item).get_origin());
		Vector2 grip = held_at;
		if (held.stowed > 0.0 && m.has_weapon && m.is_bone(back)) {
			const Transform2D on = m.whole(back);
			const Vector2 place = over(times(m.weapon_stowed_place, m.leg_length), 100.0);
			grip = between(grip, on.xform(place), held.stowed);
			const double on_back = m.weapon_stowed_angle * DEGREE - rotation_of(on);
			angle = mix(angle, on_back, held.stowed);
		}
		double room = mix(clearance, 0.0, held.firmness);
		if (m.has_ground) {
			room = mix(clearance, -length, held.firmness);
		}
		Vector2 direction = direction_at(angle);
		if (m.air_amount < 0.5 && is_nothing(m.spin)) {
			direction = keep_off_ground(direction, grip, length + held.slide, room);
		}
		m.aim_bone(item, end, direction, PI, weight);
		const Vector2 moved = grip - held_at + times(times(direction, held.slide), 1.0 - held.stowed);
		m.offsets[item] += hand.basis_xform_inv(moved);
		double across = std::cos(held.roll);
		if (std::fabs(across) < 0.18) {
			across = across >= 0.0 ? 0.18 : -0.18;
		}
		const double along = most(std::cos(held.tilt), 0.18);
		const bool is_upright = std::fabs(end.y) >= std::fabs(end.x);
		m.scales[item] *= is_upright ? vec(across, along) : vec(along, across);
		if (held.far_hand > 0.0) {
			Arm arm = m.read_arm(far_forearm);
			if (arm.is_there) {
				const Vector2 far = grip + times(times(direction, held.far_grip), std::cos(held.tilt));
				Vector2 from = arm.polar();
				arm.hand = far;
				from = between(from, arm.polar(), held.far_hand);
				m.reach(arm, arm.point_at(from.x, from.y));
			}
			m.far_arm_in_front = m.far_arm_in_front || held.far_hand > 0.5;
		}
		if (!m.has_shield) {
			m.settle_elbow(far_forearm, held.far_hand > 0.5);
		}
	}
};

struct ShieldCarry : Layer {
	int forearm = -1, shield_bone = -1, back = -1;
	void read(Motion &m, Object *from) override {
		forearm = bone(m, from, "forearm");
		shield_bone = bone(m, from, "shield_bone");
		back = bone(m, from, "back_bone");
	}
	double freedom(const Motion &m) const {
		if (!m.clip.is_there) {
			return 0.0;
		}
		if ((m.clip.kind == ATTACK || m.clip.kind == DEFENSE) && !m.clip.moves_shield) {
			return m.clip_weight * (1.0 - m.steadiness);
		}
		return m.clip_weight;
	}
	void apply(Motion &m) override {
		if (!m.has_shield || !m.has_shield_holds || !m.is_bone(shield_bone)) {
			return;
		}
		const Arm arm = m.read_arm(forearm);
		if (!arm.is_there) {
			return;
		}
		float shares[4];
		m.get_shares(shares);
		const Vector2 rest = m.read_arm(forearm, Vector2(), true).polar();
		const Vector2 now = arm.polar();
		Vector2 target;
		Shield shield;
		shield.is_there = true;
		for (int index = 0; index < 4; index++) {
			const ShieldHold &known = m.shield_holds[index];
			const Vector2 hold = vec(known.arm.x * DEGREE, known.arm.y / 100.0);
			target += times(hold + times(now - rest, known.arm_swing), shares[index]);
			shield.angle += known.angle * DEGREE * shares[index];
			shield.turn += known.turn * DEGREE * shares[index];
		}
		target.y = (real_t)within(target.y, 0.3, 1.0);
		const double free = freedom(m);
		const bool is_stowed = m.clip.is_there && m.clip.frees_hands();
		if (!is_stowed) {
			target = between(target, now, free);
			m.reach(arm, arm.point_at(target.x, target.y));
			m.settle_elbow(forearm, false);
		}
		if (m.clip.is_there) {
			if (m.clip.moves_shield) {
				shield.angle = mix(shield.angle, m.at(SHIELD_ANGLE) * DEGREE + m.aim_turn, free);
				shield.turn = mix(shield.turn, m.at(SHIELD_TURN) * DEGREE, free);
				shield.covers_body = free > 0.5;
			} else {
				const Vector2 way = m.whole(forearm).basis_xform(m.bones[forearm].tip);
				const double raised = wrapped(std::atan2((double)way.x, (double)way.y) - 80.0 * DEGREE, -PI, PI);
				shield.angle -= raised * 0.5 * free;
			}
		}
		shield.stowed = is_stowed ? m.clip_weight : 0.0;
		m.far_arm_in_front = m.far_arm_in_front || (free < 0.5 && target.x > 0.0f);
		m.shield = shield;
	}
	void finish(Motion &m) override {
		const Shield &shield = m.shield;
		if (!shield.is_there) {
			return;
		}
		const Transform2D place = m.whole(shield_bone);
		double angle = shield.angle + m.spin + m.ground_tilt;
		Vector2 spot = place.get_origin();
		if (shield.stowed > 0.0 && m.is_bone(back)) {
			const Transform2D on = m.whole(back);
			const Vector2 on_back = over(times(m.shield_stowed_place, m.leg_length), 100.0);
			spot = between(spot, on.xform(on_back), shield.stowed);
			angle = mix_angle(angle, rotation_of(on), shield.stowed);
		}
		const double width = most(std::sin(shield.turn), 0.3);
		double depth = 0.0;
		if (m.has_ground && m.ground.is_found) {
			const Vector2 size = times(vec(std::sin(angle) * width, std::cos(angle)), long_is(m.bones[shield_bone].tip));
			depth = most(spot.y + long_is(size) - m.ground.height_at(spot.x), 0.0);
		}
		spot.y = (real_t)(spot.y - depth);
		m.rotations[shield_bone] += angle_between(rotation_of(place), angle);
		m.offsets[shield_bone] += m.whole(forearm).basis_xform_inv(spot - place.get_origin());
		m.scales[shield_bone] *= vec(width, 1.0);
	}
};

struct Sway : Layer {
	std::vector<int> chain;
	double swing = 0.0, pace = 0.0, running_pace = 1.0, delay = 0.0;
	double phase = 0.0;
	void read(Motion &m, Object *from) override {
		chain = row(m, from, "chain");
		swing = number(from, "swing");
		pace = number(from, "pace");
		running_pace = number(from, "running_pace");
		delay = number(from, "delay");
	}
	void reset() override { phase = 0.0; }
	void apply(Motion &m) override {
		phase = share_of(phase + pace * mix(1.0, running_pace, m.run_amount) * m.delta);
		for (int index = 0; index < (int)chain.size(); index++) {
			const double share = (double)(index + 1) / chain.size();
			m.rotations[chain[index]] += std::sin((phase - delay * index) * TAU) * swing * share * weight;
		}
	}
};

struct Wing : Layer {
	std::vector<int> chain;
	PackedFloat32Array folded, lifted, lowered;
	double beats = 0.0, glide_beats = 0.0, opening_speed = 1.0, open_running = 0.0, offset = 0.0;
	Spring open = Spring(1.0, 0.7, 0.0), effort = Spring(1.0, 1.0, 0.0), glide = Spring(1.5, 1.0, 0.0);
	double phase = 0.0;

	void read(Motion &m, Object *from) override {
		chain = row(m, from, "chain");
		folded = from->get(StringName("folded"));
		lifted = from->get(StringName("lifted"));
		lowered = from->get(StringName("lowered"));
		beats = number(from, "beats");
		glide_beats = number(from, "glide_beats");
		opening_speed = number(from, "opening_speed");
		open_running = number(from, "open_running");
		offset = number(from, "offset");
	}
	void reset() override {
		open = Spring(1.0, 0.7, 0.0);
		effort = Spring(1.0, 1.0, 0.0);
		glide = Spring(1.5, 1.0, 0.0);
		phase = 0.0;
	}
	static double turn_at(const PackedFloat32Array &turns, int index) { return index < turns.size() ? turns[index] * DEGREE : 0.0; }
	void apply(Motion &m) override {
		open.configure(opening_speed, 0.7, 0.0);
		const double opened = within(open.update(m.delta, most(m.air_amount, m.run_amount * open_running)), 0.0, 1.15);
		double rising = within(-m.rig_velocity.y / 160.0, 0.18, 1.0);
		const double gliding = within(glide.update(m.delta, m.is_gliding ? 1.0 : 0.0), 0.0, 1.0);
		if (m.is_gliding) {
			rising = 0.5;
		}
		const double strength = within(effort.update(m.delta, rising), 0.0, 1.0);
		const double in_air = within(m.air_amount, 0.0, 1.0);
		const double flying = mix(mix(beats * 0.5, beats, strength), glide_beats, gliding);
		phase = share_of(phase + mix(0.3, flying, in_air) * m.delta);
		for (int index = 0; index < (int)chain.size(); index++) {
			const double beat = std::sin((phase + offset - 0.1 * index) * TAU);
			const double spread = opened + (1.0 - in_air) * 0.035 * beat;
			const double stroke = turn_at(beat > 0.0 ? lifted : lowered, index) * std::fabs(beat);
			const double turn = turn_at(folded, index) * (1.0 - spread) + stroke * strength * in_air;
			m.rotations[chain[index]] += turn * weight;
		}
	}
};

struct Hover : Layer {
	std::vector<int> bones;
	Vector2 drift;
	double pace = 0.0, tilt = 0.0, follow_speed = 1.0, longest_lag = 0.0;
	double phase = 0.0;
	std::vector<Spring2> followers;

	void read(Motion &m, Object *from) override {
		is_chain = true;
		bones = row(m, from, "bones");
		drift = vector(from, "drift");
		pace = number(from, "pace");
		tilt = number(from, "tilt");
		follow_speed = number(from, "follow_speed");
		longest_lag = number(from, "longest_lag");
		followers.assign(bones.size(), Spring2());
	}
	void reset() override {
		phase = 0.0;
		followers.assign(bones.size(), Spring2());
	}
	void apply(Motion &m) override {
		phase = share_of(phase + pace * m.delta);
		for (int index = 0; index < (int)bones.size(); index++) {
			const int name = bones[index];
			if (!m.is_bone(name)) {
				continue;
			}
			const double angle = (phase + index * 0.618) * TAU;
			const Transform2D parent = m.whole(m.bones[name].parent);
			const Vector2 home = m.rig_to_world.xform((parent * m.local(name)).get_origin());
			Spring2 &follower = followers[index];
			if (!follower.is_set) {
				follower.start(home);
			}
			follower.configure(follow_speed * (1.0 - 0.12 * (index % 3)), 0.75, 0.0);
			const Vector2 behind = follower.update(m.delta, home) - home;
			Vector2 lag = m.rig_to_world.affine_inverse().basis_xform(behind);
			if (longest_lag < 0.001 || lag.is_zero_approx()) {
				lag = Vector2();
			} else {
				lag = times(times(lag.normalized(), longest_lag), std::tanh(long_is(lag) / longest_lag));
			}
			const Vector2 float_by = vec(std::cos(angle), std::sin(angle)) * drift;
			m.offsets[name] += times(parent.affine_inverse().basis_xform(lag + float_by), weight);
			m.rotations[name] += std::sin(angle + 1.0) * tilt * weight;
			m.afloat[name] = 1;
		}
	}
};

std::vector<Vector2> points_of(const PackedVector2Array &from) {
	std::vector<Vector2> found(from.size());
	for (int index = 0; index < from.size(); index++) {
		found[index] = from[index];
	}
	return found;
}

constexpr double TOLERANCE = 0.4;

// LegGround.
struct LegGround {
	int thigh = -1, shin = -1, foot = -1;
	Vector2 toes;
	double knee_room = 0.0, ankle_room = 0.0, toe_room = 0.0;
	Vector3 turns;
	double lift = 0.0;

	struct Places {
		Transform2D thigh, shin, foot;
		double thigh_turn = 0.0, shin_turn = 0.0, foot_turn = 0.0;
	};

	static double depth(const Vector2 &spot, double room, const Ground &ground) { return spot.y + room - ground.height_at(spot.x) - TOLERANCE; }

	void clear(Motion &m) {
		const Ground &ground = m.ground;
		Places at;
		at.thigh = m.whole(thigh);
		at.shin = at.thigh * m.local(shin);
		at.foot = at.shin * m.local(foot);
		at.thigh_turn = rotation_of(at.thigh);
		at.shin_turn = rotation_of(at.shin);
		at.foot_turn = rotation_of(at.foot);
		double wanted = 0.0;
		Vector3 out = turns_out(at, ground, wanted);
		for (int step = 0; step < (m.is_airborne ? 0 : 3); step++) {
			const double deep = toe_depth(at, out, ground);
			if (deep <= 0.0) {
				break;
			}
			wanted += deep;
			out = turns_out(at, ground, wanted);
		}
		lift = mix(lift, wanted, 1.0 - std::exp(-22.0 * m.delta));
		if (lift != wanted) {
			out = turns_out(at, ground, lift);
		}
		const double furthest = 1000.0 * DEGREE * m.delta;
		for (int index = 0; index < 3; index++) {
			const double change = angle_between(turns[index], out[index]);
			turns[index] = (real_t)wrapped(turns[index] + within(change, -furthest, furthest), -PI, PI);
		}
		const double pose_bend = at.shin_turn - at.thigh_turn;
		const double bend = wrapped(pose_bend + turns.y - turns.x, -PI, PI);
		turns.y = (real_t)(turns.y + (within_joint(KNEE_LIMITS, bend) - bend));
		m.rotations[thigh] += turns.x;
		m.rotations[shin] += (double)turns.y - (double)turns.x;
		m.rotations[foot] += (double)turns.z - (double)turns.y;
	}
	Vector3 turns_out(const Places &at, const Ground &ground, double raised) const {
		const Vector2 hip = at.thigh.get_origin();
		const Vector2 knee = at.shin.get_origin();
		const Vector2 ankle = at.foot.get_origin();
		const double upper = hip.distance_to(knee);
		const double lower = knee.distance_to(ankle);
		Vector2 new_ankle = ankle;
		const double lowest = ground.height_at(ankle.x) - ankle_room - raised + TOLERANCE;
		new_ankle.y = (real_t)least(ankle.y, lowest);
		Vector2 reach = new_ankle - hip;
		const double shortest = (upper + lower) * 0.36;
		if (long_is(reach) < shortest && new_ankle != ankle) {
			const double across = std::sqrt(most(shortest * shortest - (double)reach.y * (double)reach.y, 0.0));
			reach.x = (real_t)(ankle.x >= hip.x ? across : -across);
		}
		Vector2 new_knee = knee;
		if (new_ankle != ankle) {
			new_knee = solve_joint(hip, hip + reach, upper, lower, Vector2(reach.y, -reach.x));
		}
		new_knee = raise_knee(hip, new_knee, ground);
		const Vector2 new_shin = hip + reach - new_knee;
		const double thigh_turn = angle_to(knee - hip, new_knee - hip);
		double shin_turn = angle_to(ankle - knee, new_shin);
		const double bend = wrapped(at.shin_turn + shin_turn - at.thigh_turn - thigh_turn, -PI, PI);
		shin_turn += within_joint(KNEE_LIMITS, bend) - bend;
		return Vector3((real_t)thigh_turn, (real_t)shin_turn, (real_t)foot_turn(at, shin_turn, new_knee, ground));
	}
	double toe_depth(const Places &at, const Vector3 &out, const Ground &ground) const {
		const Vector2 knee = at.shin.get_origin() - at.thigh.get_origin();
		const Vector2 ankle = at.foot.get_origin() - at.shin.get_origin();
		const Vector2 end = times(Vector2::from_angle((real_t)(at.foot_turn + out.z)), long_is(toes));
		const Vector2 spot = at.thigh.get_origin() + knee.rotated(out.x) + ankle.rotated(out.y);
		return depth(spot + end, toe_room, ground);
	}
	Vector2 raise_knee(const Vector2 &hip, const Vector2 &knee, const Ground &ground) const {
		constexpr double STEP = 6.0 * DEGREE;
		Vector2 way = knee - hip;
		const double side = way.x >= 0.0f ? -1.0 : 1.0;
		double deep = depth(hip + way, knee_room, ground);
		for (int step = 0; step < 14; step++) {
			if (deep <= 0.0) {
				break;
			}
			Vector2 raised = turned(way, side * STEP);
			const double next = depth(hip + raised, knee_room, ground);
			if (next <= 0.0) {
				raised = turned(way, side * STEP * deep / most(deep - next, 0.01));
			}
			way = raised;
			deep = next;
		}
		return hip + way;
	}
	double foot_turn(const Places &at, double shin_turn, const Vector2 &knee, const Ground &ground) const {
		const double leg = at.shin_turn + shin_turn;
		const double before = at.foot_turn;
		const Vector2 ankle = knee + turned(at.foot.get_origin() - at.shin.get_origin(), shin_turn);
		const double length = long_is(toes);
		const double drop = ground.height_at(ankle.x) - toe_room - ankle.y + TOLERANCE;
		double wanted = before;
		const Vector2 end = times(Vector2::from_angle((real_t)before), length);
		if (drop < length && end.y > drop) {
			const double level = std::asin(within(drop / length, -1.0, 1.0));
			wanted = end.x >= 0.0f ? level : PI - level;
		}
		const double ankle_bend = within_joint(ANKLE_LIMITS, angle_between(leg, wanted));
		return wrapped(leg + ankle_bend - before, -PI, PI);
	}
};

struct Limb {
	std::vector<int> bones;
	std::vector<Vector2> ends;
	std::vector<float> radii, sides;

	void read(Motion &m, Object *from) {
		if (from == nullptr) {
			return;
		}
		bones = row(m, from, "bones");
		ends = points_of(from->get(StringName("ends")));
		const PackedFloat32Array thick = from->get(StringName("radii"));
		const PackedFloat32Array leans = from->get(StringName("sides"));
		for (int index = 0; index < thick.size(); index++) {
			radii.push_back(thick[index]);
			sides.push_back(leans[index]);
		}
	}
};

} // namespace

namespace godot {

// BodyGround with SwiftGround on top, and AppendageGround.
struct BodyGround {
	struct Outline {
		int bone = -1;
		double reach = 0.0;
		std::vector<Vector2> points;
	};
	struct Piece {
		int bone = -1;
		int parent = -1;
		std::vector<Vector2> outline;
		double turn = 0.0;
	};
	int64_t mask = 1;
	std::vector<Outline> outlines;
	std::vector<LegGround> legs;
	Limb near_arm, far_arm, item;
	Vector2 item_sides;
	std::vector<Piece> pieces;
	double tipped = 0.0;

	void read(Motion &m, Object *from, Object *appendages) {
		const Dictionary shapes = from->get(StringName("_outlines"));
		const Dictionary reaches = from->get(StringName("_outline_reaches"));
		const Array names = shapes.keys();
		for (int index = 0; index < names.size(); index++) {
			Outline outline;
			outline.bone = m.place_of(names[index]);
			outline.reach = reaches[names[index]];
			outline.points = points_of(shapes[names[index]]);
			outlines.push_back(outline);
		}
		const Array known = from->get(StringName("_legs"));
		for (int index = 0; index < known.size(); index++) {
			Object *leg = known[index];
			LegGround read;
			read.thigh = bone(m, leg, "_thigh");
			read.shin = bone(m, leg, "_shin");
			read.foot = bone(m, leg, "_foot");
			read.toes = vector(leg, "_toes");
			read.knee_room = number(leg, "_knee_room");
			read.ankle_room = number(leg, "_ankle_room");
			read.toe_room = number(leg, "_toe_room");
			legs.push_back(read);
		}
		near_arm.read(m, thing(from, "_near_arm"));
		far_arm.read(m, thing(from, "_far_arm"));
		item.read(m, thing(from, "_item"));
		item_sides = vector(from, "_item_sides");
		const Array hanging = appendages->get(StringName("_pieces"));
		for (int index = 0; index < hanging.size(); index++) {
			Object *piece = hanging[index];
			Piece read;
			read.bone = bone(m, piece, "bone");
			read.outline = points_of(piece->get(StringName("outline")));
			const int parent = (int)hanging.find(piece->get(StringName("parent")));
			read.parent = parent < index ? parent : -1;
			pieces.push_back(read);
		}
	}
	void trunk_points(const Motion &m, std::vector<Vector2> &points) const {
		points.clear();
		for (const Outline &outline : outlines) {
			const Transform2D place = m.whole(outline.bone);
			for (const Vector2 &point : outline.points) {
				points.push_back(place.xform(point));
			}
		}
	}
	void apply(Motion &m) {
		if (tipped > 0.0) {
			keep_out_of_walls(m);
		}
		if (!m.ground.is_found) {
			return;
		}
		if (tipped > 0.0 || is_trunk_in_ground(m)) {
			rest_trunk(m);
		}
		for (LegGround &leg : legs) {
			leg.clear(m);
		}
		bool moved = false;
		if (!m.clip.is_there || !m.clip.handholds) {
			clear(m, far_arm);
			moved = clear(m, near_arm);
		}
		if (!item.bones.empty()) {
			face_item_down(m);
			shorten_item(m);
			moved = clear(m, item) || moved;
			if (moved && tipped <= 0.0) {
				hold_again(m);
			}
		}
	}
	bool is_trunk_in_ground(const Motion &m) const {
		for (const Outline &outline : outlines) {
			if (m.whole(outline.bone).get_origin().y + outline.reach > m.ground.top) {
				return true;
			}
		}
		return false;
	}
	void keep_out_of_walls(Motion &m) {
		if (!m.has_probe) {
			return;
		}
		double back = 0.0;
		double front = 0.0;
		std::vector<Vector2> points;
		trunk_points(m, points);
		for (const Vector2 &point : points) {
			back = least(back, point.x);
			front = most(front, point.x);
		}
		double shift = 0.0;
		for (double reach : { back, front }) {
			const double height = -0.25 * m.leg_length;
			const Dictionary hit = m.probe.call(m.rig_to_world.xform(vec(0.0, height)), m.rig_to_world.xform(vec(reach, height)), mask);
			if (!hit.is_empty() && std::fabs((double)((Vector2)hit["normal"]).x) > 0.9) {
				shift += m.rig_to_world.affine_inverse().xform((Vector2)hit["position"]).x - reach;
			}
		}
		m.move_all(vec(shift * tipped, 0.0));
	}
	void rest_trunk(Motion &m) {
		std::vector<Vector2> points;
		trunk_points(m, points);
		if (points.empty()) {
			return;
		}
		const double down = tipped * (1.0 - m.air_amount);
		if (down > 0.0) {
			double back = NEVER;
			double front = -NEVER;
			for (const Vector2 &point : points) {
				back = least(back, point.x);
				front = most(front, point.x);
			}
			const double turn = (m.ground.slope_between(back, front) - m.ground_tilt) * down;
			m.turn_around(turned(m.spin_center, m.ground_tilt), turn);
			trunk_points(m, points);
		}
		double room = -m.ground.depth_of(Transform2D(), points);
		if (room == NEVER) {
			return;
		}
		room += 1.2;
		m.move_all(vec(0.0, room < 0.0 ? room : room * down));
	}
	double depth(const Motion &m, const Vector2 &joint, const Vector2 &arm, double radius) const {
		const double across = radius * std::fabs((double)arm.x) / most(long_is(arm), 0.01);
		double deepest = -NEVER;
		for (double share : { 0.5, 0.75, 1.0 }) {
			const Vector2 spot = joint + times(arm, share);
			deepest = most(deepest, spot.y + across - m.ground.height_at(spot.x));
		}
		return deepest;
	}
	Vector2 turn_out(const Motion &m, const Vector2 &joint, const Vector2 &arm, double radius, double side, double room) const {
		if (depth(m, joint, arm, radius) + room <= TOLERANCE) {
			return arm;
		}
		double furthest = std::fabs(wrapped(angle_to(arm, Vector2(0, -1)), -PI, PI));
		if (sign(arm.x) != side) {
			furthest = TAU - furthest;
		}
		double nearest = 0.0;
		for (int step = 0; step < 9; step++) {
			const double middle = (nearest + furthest) / 2.0;
			if (depth(m, joint, turned(arm, -side * middle), radius) + room > TOLERANCE) {
				nearest = middle;
			} else {
				furthest = middle;
			}
		}
		return turned(arm, -side * furthest);
	}
	bool clear(Motion &m, Limb &limb) {
		const int count = (int)limb.bones.size();
		if (count == 0) {
			return false;
		}
		Transform2D places[4];
		places[0] = m.whole(limb.bones[0]);
		for (int index = 1; index < count; index++) {
			places[index] = places[index - 1] * m.local(limb.bones[index]);
		}
		Vector2 joint = places[0].get_origin();
		double parent_turn = 0.0;
		bool is_moved = false;
		for (int index = 0; index < count; index++) {
			const Transform2D &place = places[index];
			const int name = limb.bones[index];
			const bool is_joint = index + 1 < count;
			Vector2 drawn_end = limb.ends[index];
			if (is_joint) {
				drawn_end += m.offsets[limb.bones[index + 1]];
			}
			drawn_end *= m.scales[name];
			const Vector2 arm = place.basis_xform(drawn_end);
			Vector2 wanted = is_moved ? place.xform(drawn_end) - joint : arm;
			if (long_is(wanted) < 0.01) {
				wanted = arm;
			}
			const double length = long_is(arm);
			wanted = times(wanted.normalized(), length);
			const double lean = wanted.x / most(long_is(wanted), 0.01);
			if (std::fabs(lean) > 0.2) {
				limb.sides[index] = (float)sign(lean);
			}
			double radius = limb.radii[index];
			double room = 0.0;
			if (is_joint && radius > 0.0) {
				room = most(radius - 1.2, 0.0);
				radius = 0.0;
			}
			Vector2 found = wanted;
			if (joint.y + most(wanted.y, 0.0) + radius + room > m.ground.top) {
				found = turn_out(m, joint, wanted, radius, limb.sides[index], room);
			}
			const double turn = angle_to(arm, found);
			if (std::fabs(turn) * length > 0.01) {
				is_moved = true;
			}
			m.rotations[name] += turn - parent_turn;
			parent_turn = turn;
			joint += found;
		}
		return is_moved;
	}
	void face_item_down(const Motion &m) {
		const int name = item.bones[0];
		const Vector2 end = item.ends[0];
		const Vector2 sideways = std::fabs(end.y) >= std::fabs(end.x) ? Vector2(1, 0) : Vector2(0, 1);
		const Vector2 across = m.whole(name).basis_xform(sideways * m.scales[name]);
		const double below = across.y > 0.0f ? item_sides.y : item_sides.x;
		item.radii[0] = (float)(below * long_is(across));
	}
	void shorten_item(Motion &m) {
		const int name = item.bones[0];
		const Transform2D place = m.whole(name);
		const Vector2 joint = place.get_origin();
		const Vector2 drawn_end = item.ends[0] * m.scales[name];
		const double radius = item.radii[0];
		if (joint.y + (long_is(drawn_end) + std::fabs(radius)) <= m.ground.top) {
			return;
		}
		const Vector2 arm = place.basis_xform(drawn_end);
		const double steepness = smooth(0.5, 0.85, arm.y / most(long_is(arm), 0.01));
		if (steepness <= 0.0 || depth(m, joint, arm, radius) <= TOLERANCE) {
			return;
		}
		double fits = 0.3;
		double too_long = 1.0;
		for (int step = 0; step < 9; step++) {
			const double middle = (fits + too_long) / 2.0;
			if (depth(m, joint, times(arm, middle), radius) <= TOLERANCE) {
				fits = middle;
			} else {
				too_long = middle;
			}
		}
		const double seen = mix(1.0, fits, steepness);
		const bool is_upright = std::fabs(drawn_end.y) >= std::fabs(drawn_end.x);
		m.scales[name] *= is_upright ? vec(1.0, seen) : vec(seen, 1.0);
	}
	void hold_again(Motion &m) {
		const Held &held = m.held;
		if (!held.is_there || held.far_hand < 0.5 || far_arm.bones.empty()) {
			return;
		}
		const Arm arm = m.read_arm(far_arm.bones[1]);
		const Transform2D place = m.whole(item.bones[0]);
		const Vector2 along = place.basis_xform(item.ends[0]).normalized();
		const Vector2 grip = place.get_origin() + times(times(along, held.far_grip - held.slide), std::cos(held.tilt));
		m.reach(arm, between(arm.hand, grip, held.far_hand));
	}

	void apply_pieces(Motion &m) {
		if (!m.ground.is_found) {
			return;
		}
		for (Piece &piece : pieces) {
			Transform2D place = m.whole(piece.bone);
			const double carried = piece.parent >= 0 ? pieces[piece.parent].turn : 0.0;
			place = place.rotated_local((real_t)-carried);
			const double side = piece.turn != 0.0 ? sign(piece.turn) : sign(carried);
			const double wanted = find_turn(piece, place, m.ground, side);
			piece.turn = toward(piece.turn, wanted, 14.0 * m.delta);
			if (piece.turn != carried) {
				m.rotations[piece.bone] += piece.turn - carried;
			}
		}
	}
	static double depth_at(double turn, const Piece &piece, const Transform2D &place, const Ground &ground) {
		return ground.depth_of(place.rotated_local((real_t)turn), piece.outline);
	}
	static double find_turn(const Piece &piece, const Transform2D &place, const Ground &ground, double side) {
		constexpr double SINK = 1.0;
		constexpr int TRIES = 18;
		constexpr double TRY = PI / TRIES;
		if (depth_at(0.0, piece, place, ground) <= SINK) {
			return 0.0;
		}
		double best = 0.0;
		double shallowest = NEVER;
		for (int step = 1; step <= TRIES; step++) {
			for (double way : { 1.0, -1.0 }) {
				if (way == -side) {
					continue;
				}
				const double turn = way * step * TRY;
				const double deep = depth_at(turn, piece, place, ground);
				if (deep <= SINK) {
					double inside = turn - way * TRY;
					double outside = turn;
					for (int half = 0; half < 4; half++) {
						const double middle = (inside + outside) * 0.5;
						if (depth_at(middle, piece, place, ground) > SINK) {
							inside = middle;
						} else {
							outside = middle;
						}
					}
					return outside;
				}
				if (deep < shallowest) {
					shallowest = deep;
					best = turn;
				}
			}
		}
		return best;
	}
};

Motion::~Motion() {}

} // namespace godot

namespace {

// As in QuickAnimator.Kind.
Layer *create(int kind) {
	switch (kind) {
		case 1:
			return new IdleBreath;
		case 2:
			return new GaitCycle;
		case 3:
			return new BodyLean;
		case 4:
			return new AirPose;
		case 5:
			return new WeaponHold;
		case 6:
			return new Action;
		case 7:
			return new Recoil;
		case 8:
			return new Footing;
		case 9:
			return new Turning;
		case 10:
			return new Shoulder;
		case 11:
			return new SquashStretch;
		case 12:
			return new LegIK;
		case 13:
			return new LookAt;
		case 14:
			return new SpringBones;
		case 15:
			return new ChainPhysics;
		case 16:
			return new Blink;
		case 17:
			return new HeldItem;
		case 18:
			return new ShieldCarry;
		case 19:
			return new Sway;
		case 20:
			return new Wing;
		case 21:
			return new Hover;
	}
	return new Layer;
}

} // namespace

QuickMotion::QuickMotion() :
		motion(new Motion) {}
QuickMotion::~QuickMotion() {}

int64_t QuickMotion::version() { return 1; }

void QuickMotion::set_up(const Array &p_bones, const Array &p_nodes, const Array &p_layers, const PackedInt32Array &p_kinds, double p_leg_length) {
	motion.reset(new Motion);
	Motion &m = *motion;
	m.leg_length = p_leg_length;
	for (int index = 0; index < p_bones.size(); index++) {
		Object *from = p_bones[index];
		const int place = bone(m, from, "name");
		const StringName parent = from->get(StringName("parent_name"));
		Bone &read = m.bones[place];
		read.is_there = true;
		read.parent = parent == StringName() ? -1 : m.places[parent];
		read.rest_position = vector(from, "rest_position");
		read.rest_rotation = number(from, "rest_rotation");
		read.tip = vector(from, "tip");
		m.nodes.push_back(Object::cast_to<Node2D>((Object *)p_nodes[index]));
	}
	m.real_bones = (int)p_bones.size();
	for (int index = 0; index < p_layers.size(); index++) {
		Object *from = p_layers[index];
		Layer *layer = create(from == nullptr ? 0 : p_kinds[index]);
		m.layers.emplace_back(layer);
		if (from == nullptr) {
			continue;
		}
		layer->is_enabled = truth(from, "enabled");
		layer->weight = number(from, "weight");
		layer->read(m, from);
	}
}

void QuickMotion::set_up_ground(Object *p_ground, Object *p_appendages, int64_t p_mask) {
	Motion &m = *motion;
	m.has_ground = true;
	m.body_ground_owner.reset(new BodyGround);
	m.body_ground = m.body_ground_owner.get();
	m.body_ground->mask = p_mask;
	m.body_ground->read(m, p_ground, p_appendages);
}

void QuickMotion::forget(bool p_only_chains) {
	for (std::unique_ptr<Layer> &layer : motion->layers) {
		if (layer->is_chain || !p_only_chains) {
			layer->reset();
		}
	}
}

void QuickMotion::set_clip(bool p_is_there, const PackedFloat64Array &p_facts) {
	Clip clip;
	// 0 is no clip, and no two that follow one another are the same.
	static int serial = 0;
	if (p_is_there) {
		serial++;
		clip.serial = serial;
		const double *facts = p_facts.ptr();
		clip.is_there = true;
		clip.kind = (int)facts[0];
		clip.legs = (int)facts[1];
		clip.strikes_with = (int)facts[2];
		clip.strike_from = facts[3];
		clip.strike_to = facts[4];
		clip.next_from = facts[5];
		clip.lead_out = facts[6];
		clip.aim_share = facts[7];
		clip.handholds = facts[8] != 0.0;
		clip.keeps_hold = facts[9] != 0.0;
		clip.moves_shield = facts[10] != 0.0;
		clip.follows_slope = facts[11] != 0.0;
		clip.stows_weapon = facts[12] != 0.0;
		clip.works_in_air = facts[13] != 0.0;
		clip.leaves_ground = facts[14] != 0.0;
		clip.aims_leg = facts[15] != 0.0;
		clip.far_arm_in_front = facts[16] != 0.0;
		clip.lets_look = facts[17] != 0.0;
	}
	motion->clip = clip;
}

void QuickMotion::set_drawing(bool p_is_there, const PackedFloat32Array &p_times, const Array &p_values, const Array &p_slopes, const Array &p_steps) {
	Drawing drawing;
	drawing.is_there = p_is_there;
	for (int index = 0; index < p_times.size(); index++) {
		drawing.times.push_back(p_times[index]);
		const PackedFloat32Array values = p_values[index];
		const PackedFloat32Array slopes = p_slopes[index];
		drawing.values.emplace_back(values.ptr(), values.ptr() + values.size());
		drawing.slopes.emplace_back(slopes.ptr(), slopes.ptr() + slopes.size());
	}
	for (int index = 0; index < p_steps.size() && index < 2; index++) {
		drawing.steps[index] = points_of(p_steps[index]);
	}
	motion->drawing = drawing;
}

void QuickMotion::set_weapon(bool p_is_there, bool p_has_holds, const PackedFloat64Array &p_facts) {
	Motion &m = *motion;
	m.has_weapon = p_is_there;
	m.has_weapon_holds = p_has_holds;
	if (!p_is_there) {
		return;
	}
	const double *facts = p_facts.ptr();
	m.weapon_stowed_place = vec(facts[0], facts[1]);
	m.weapon_stowed_angle = facts[2];
	m.heft = facts[3];
	facts += 4;
	for (int index = 0; index < 4 && p_has_holds; index++, facts += 12) {
		Hold &hold = m.holds[index];
		hold.arm = vec(facts[0], facts[1]);
		hold.arm_swing = facts[2];
		hold.weapon_angle = facts[3];
		hold.weapon_roll = facts[4];
		hold.weapon_slide = facts[5];
		hold.far_hand = facts[6];
		hold.far_grip = facts[7];
		hold.torso = facts[8];
		hold.chest_turn = facts[9];
		hold.stance = facts[10];
		hold.crouch = facts[11];
	}
}

void QuickMotion::set_shield(bool p_is_there, bool p_has_holds, const PackedFloat64Array &p_facts) {
	Motion &m = *motion;
	m.has_shield = p_is_there;
	m.has_shield_holds = p_has_holds;
	if (!p_is_there) {
		return;
	}
	const double *facts = p_facts.ptr();
	m.shield_stowed_place = vec(facts[0], facts[1]);
	m.steadiness = facts[2];
	facts += 3;
	for (int index = 0; index < 4 && p_has_holds; index++, facts += 5) {
		ShieldHold &hold = m.shield_holds[index];
		hold.arm = vec(facts[0], facts[1]);
		hold.arm_swing = facts[2];
		hold.angle = facts[3];
		hold.turn = facts[4];
	}
}

void QuickMotion::set_ground(const PackedFloat32Array &p_heights, const PackedFloat32Array &p_edges, const PackedByteArray &p_breaks, const PackedFloat64Array &p_facts) {
	Ground &ground = motion->ground;
	ground.is_known = p_heights.size() == Ground::SPOTS;
	for (int index = 0; index < Ground::SPOTS && ground.is_known; index++) {
		ground.heights[index] = p_heights[index];
		ground.edges[index] = p_edges[index];
		ground.breaks[index] = p_breaks[index] == 1;
	}
	ground.is_found = p_facts[0] != 0.0;
	ground.is_level = p_facts[1] != 0.0;
	ground.reach = p_facts[2];
	ground.top = p_facts[3];
}

void QuickMotion::set_room_ahead(double p_room) { motion->room_ahead = p_room; }

void QuickMotion::begin(const PackedFloat64Array &p_facts, const Transform2D &p_rig_to_world, const PackedFloat32Array &p_frame, const Callable &p_probe) {
	Motion &m = *motion;
	m.reset();
	const double *facts = p_facts.ptr();
	m.delta = facts[0];
	m.facing = facts[1];
	m.just_turned = facts[2] != 0.0;
	m.body_turn = facts[3];
	m.rig_velocity = vec(facts[4], facts[5]);
	m.move_amount = facts[6];
	m.run_amount = facts[7];
	m.air_amount = facts[8];
	m.rig_scale = facts[9];
	m.aim = facts[10];
	m.velocity = vec(facts[11], facts[12]);
	m.on_floor = facts[13] != 0.0;
	m.just_landed = facts[14] != 0.0;
	m.impact_speed = facts[15];
	m.has_look_target = facts[16] != 0.0;
	m.look_target = vec(facts[17], facts[18]);
	m.is_gliding = facts[19] != 0.0;
	m.time = facts[20];
	m.clip_weight = facts[21];
	m.moved = vec(facts[22], facts[23]);
	m.clip_velocity = vec(facts[24], facts[25]);
	m.is_leaving = facts[26] != 0.0;
	m.is_airborne = facts[27] != 0.0;
	m.recoil_rests = facts[28] != 0.0;
	m.recoil_turn = facts[29];
	m.recoil_shift = vec(facts[30], facts[31]);
	m.room_ahead = facts[32];
	m.rig_to_world = p_rig_to_world;
	for (int index = 0; index < COUNT && index < p_frame.size(); index++) {
		m.frame[index] = p_frame[index];
	}
	m.has_probe = p_probe.is_valid();
	if (m.has_probe) {
		m.probe = p_probe;
	}
}

void QuickMotion::apply(int64_t p_from, int64_t p_to) {
	for (int64_t index = p_from; index < p_to; index++) {
		if (motion->layers[index]->is_enabled) {
			motion->layers[index]->apply(*motion);
		}
	}
}

void QuickMotion::turn(const StringName &p_bone, double p_amount) { motion->rotations[motion->place_of(p_bone)] += p_amount; }

void QuickMotion::shift(const StringName &p_bone, const Vector2 &p_amount) { motion->offsets[motion->place_of(p_bone)] += p_amount; }

void QuickMotion::spin() {
	Motion &m = *motion;
	m.turn_around(m.spin_center, m.spin);
	m.turn_around(Vector2(), m.ground_tilt);
	if (m.body_ground != nullptr) {
		m.body_ground->tipped = smooth(0.0, 50.0 * DEGREE, std::fabs(wrapped(m.spin, -PI, PI)));
	}
}

void QuickMotion::rest_on_ground() {
	if (motion->body_ground != nullptr) {
		motion->body_ground->apply(*motion);
		motion->body_ground->apply_pieces(*motion);
	}
}

void QuickMotion::finish(int64_t p_from, int64_t p_to) {
	for (int64_t index = p_from; index < p_to; index++) {
		if (motion->layers[index]->is_enabled) {
			motion->layers[index]->finish(*motion);
		}
	}
}

Vector2 QuickMotion::move_bones() {
	Motion &m = *motion;
	for (int index = 0; index < m.real_bones; index++) {
		const Bone &known = m.bones[index];
		m.nodes[index]->set_transform(Transform2D((real_t)(known.rest_rotation + m.rotations[index]), m.scales[index], 0, known.rest_position + m.offsets[index]));
	}
	return m.body_scale;
}

PackedFloat64Array QuickMotion::get_marks() const {
	const Motion &m = *motion;
	const Held &held = m.held;
	const Shield &shield = m.shield;
	const double marks[] = {
		(double)held.is_there, held.angle, held.roll, held.tilt, held.slide, held.far_hand, held.far_grip, held.stowed, held.firmness, held.striking_end.x, held.striking_end.y,
		(double)shield.is_there, shield.angle, shield.turn, shield.stowed, (double)shield.covers_body,
		m.aim_turn, (double)m.far_arm_in_front, m.spin, m.spin_center.x, m.spin_center.y, m.ground_tilt, m.body_scale.x, m.body_scale.y
	};
	constexpr int SIZE = sizeof(marks) / sizeof(double);
	PackedFloat64Array found;
	found.resize(SIZE);
	std::copy(marks, marks + SIZE, found.ptrw());
	return found;
}

double QuickMotion::get_rotation_of(const StringName &p_bone) { return motion->rotations[motion->place_of(p_bone)]; }

PackedFloat64Array QuickMotion::save(const Array &p_feet) {
	Motion &m = *motion;
	PackedFloat64Array pose;
	pose.resize(m.real_bones * 6 + p_feet.size() * 9);
	double *to = pose.ptrw();
	for (int index = 0; index < m.real_bones; index++, to += 6) {
		to[0] = m.rotations[index];
		to[1] = m.offsets[index].x;
		to[2] = m.offsets[index].y;
		to[3] = m.scales[index].x;
		to[4] = m.scales[index].y;
		to[5] = m.afloat[index];
	}
	for (int index = 0; index < p_feet.size(); index++, to += 9) {
		const FootTarget &foot = m.feet[m.place_of(p_feet[index])];
		to[0] = foot.is_there && foot.has_stance;
		to[1] = foot.ground.x;
		to[2] = foot.ground.y;
		to[3] = foot.lift;
		to[4] = foot.pitch;
		to[5] = foot.standing.x;
		to[6] = foot.standing.y;
		to[7] = foot.rest.x;
		to[8] = foot.rest.y;
	}
	return pose;
}

void QuickMotion::load(const PackedFloat64Array &p_pose, const Array &p_feet) {
	Motion &m = *motion;
	const double *from = p_pose.ptr();
	for (int index = 0; index < m.real_bones; index++, from += 5) {
		m.rotations[index] = from[0];
		m.offsets[index] = vec(from[1], from[2]);
		m.scales[index] = vec(from[3], from[4]);
	}
	for (int index = 0; index < p_feet.size(); index++, from += 5) {
		FootTarget &foot = m.feet[m.place_of(p_feet[index])];
		if (from[0] != 0.0) {
			foot.ground = vec(from[1], from[2]);
			foot.lift = from[3];
			foot.pitch = from[4];
		}
	}
	Held held;
	held.is_there = from[0] != 0.0;
	held.angle = from[1];
	held.roll = from[2];
	held.tilt = from[3];
	held.slide = from[4];
	held.far_hand = from[5];
	held.far_grip = from[6];
	held.stowed = from[7];
	held.firmness = from[8];
	held.striking_end = vec(from[9], from[10]);
	m.held = held;
	from += 11;
	if (m.shield.is_there) {
		m.shield.angle = from[0];
		m.shield.turn = from[1];
	}
	m.aim_turn = from[2];
	m.far_arm_in_front = from[3] != 0.0;
	m.body_scale = vec(from[4], from[5]);
}

void QuickMotion::_bind_methods() {
	ClassDB::bind_static_method("QuickMotion", D_METHOD("version"), &QuickMotion::version);
	ClassDB::bind_method(D_METHOD("set_up", "bones", "nodes", "layers", "kinds", "leg_length"), &QuickMotion::set_up);
	ClassDB::bind_method(D_METHOD("set_up_ground", "ground", "appendages", "mask"), &QuickMotion::set_up_ground);
	ClassDB::bind_method(D_METHOD("forget", "only_chains"), &QuickMotion::forget);
	ClassDB::bind_method(D_METHOD("set_clip", "is_there", "facts"), &QuickMotion::set_clip);
	ClassDB::bind_method(D_METHOD("set_drawing", "is_there", "times", "values", "slopes", "steps"), &QuickMotion::set_drawing);
	ClassDB::bind_method(D_METHOD("set_weapon", "is_there", "has_holds", "facts"), &QuickMotion::set_weapon);
	ClassDB::bind_method(D_METHOD("set_shield", "is_there", "has_holds", "facts"), &QuickMotion::set_shield);
	ClassDB::bind_method(D_METHOD("set_ground", "heights", "edges", "breaks", "facts"), &QuickMotion::set_ground);
	ClassDB::bind_method(D_METHOD("set_room_ahead", "room"), &QuickMotion::set_room_ahead);
	ClassDB::bind_method(D_METHOD("begin", "facts", "rig_to_world", "frame", "probe"), &QuickMotion::begin);
	ClassDB::bind_method(D_METHOD("apply", "from", "to"), &QuickMotion::apply);
	ClassDB::bind_method(D_METHOD("turn", "bone", "amount"), &QuickMotion::turn);
	ClassDB::bind_method(D_METHOD("shift", "bone", "amount"), &QuickMotion::shift);
	ClassDB::bind_method(D_METHOD("spin"), &QuickMotion::spin);
	ClassDB::bind_method(D_METHOD("rest_on_ground"), &QuickMotion::rest_on_ground);
	ClassDB::bind_method(D_METHOD("finish", "from", "to"), &QuickMotion::finish);
	ClassDB::bind_method(D_METHOD("move_bones"), &QuickMotion::move_bones);
	ClassDB::bind_method(D_METHOD("get_marks"), &QuickMotion::get_marks);
	ClassDB::bind_method(D_METHOD("get_rotation_of", "bone"), &QuickMotion::get_rotation_of);
	ClassDB::bind_method(D_METHOD("save", "feet"), &QuickMotion::save);
	ClassDB::bind_method(D_METHOD("load", "pose", "feet"), &QuickMotion::load);
}
