#include "quick_cloth.h"
#include "quick_motion.h"

#include <gdextension_interface.h>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;

static void start(ModuleInitializationLevel p_level) {
	if (p_level == MODULE_INITIALIZATION_LEVEL_SCENE) {
		GDREGISTER_CLASS(QuickCloth);
		GDREGISTER_CLASS(QuickMotion);
	}
}

static void stop(ModuleInitializationLevel p_level) {}

extern "C" GDExtensionBool GDE_EXPORT quick_cloth_start(GDExtensionInterfaceGetProcAddress p_get_address, GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	GDExtensionBinding::InitObject init(p_get_address, p_library, r_initialization);
	init.register_initializer(start);
	init.register_terminator(stop);
	init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init.init();
}
