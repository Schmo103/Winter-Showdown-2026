#include "register_types.h"
#include "quick_cloth.h"
#include "quick_motion.h"
#include "core/object/class_db.h"
void initialize_quick_cloth_module(ModuleInitializationLevel p_level) {
	if (p_level == MODULE_INITIALIZATION_LEVEL_SCENE) {
		GDREGISTER_CLASS(godot::QuickCloth);
		GDREGISTER_CLASS(godot::QuickMotion);
	}
}
void uninitialize_quick_cloth_module(ModuleInitializationLevel p_level) {}
