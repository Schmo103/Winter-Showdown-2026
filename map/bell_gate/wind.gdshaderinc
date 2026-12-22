// The wind on the map, shared by everything it moves. It blows to the left, in gusts that
// cross the map from right to left.

// How hard it blows at x, in map pixels, from about 0 to 1.
float gust(float x, float time) {
	float at = time + x * 0.0016;
	return 0.45 + 0.30 * sin(at * 0.62) + 0.25 * sin(at * 0.37 + 1.3) * sin(at * 1.07);
}

// How far something springy leans at x, from about -1 to 0.4. Below 0 is downwind. pace is
// how fast it swings by itself, phase keeps neighbors out of step.
float lean(float x, float time, float pace, float phase) {
	float strength = gust(x, time);
	return -strength * 0.6 + sin(time * pace + phase) * (0.12 + 0.28 * strength);
}
