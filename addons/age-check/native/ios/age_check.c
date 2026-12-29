// Shows AgeCheck.swift to Godot as a class with ask() and take().
#include "gdextension_interface.h"
#include <stdlib.h>

void age_check_ask(void);
char *age_check_take(void);

typedef struct { uint64_t data; } Text;        // Godot's String and StringName are both one pointer wide

static GDExtensionClassLibraryPtr library;
static GDExtensionInterfaceStringNameNewWithLatin1Chars new_name;
static GDExtensionInterfaceStringNewWithUtf8Chars new_text;
static GDExtensionInterfaceClassdbConstructObject3 construct;
static GDExtensionInterfaceObjectSetInstance set_instance;
static GDExtensionInterfaceClassdbRegisterExtensionClass6 register_class;
static GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method;
static GDExtensionInterfaceClassdbUnregisterExtensionClass unregister_class;
static GDExtensionVariantFromTypeConstructorFunc text_to_variant;
static GDExtensionPtrDestructor free_text;
static Text class_name, parent_name, ask_name, take_name, no_name, no_text;

static GDExtensionObjectPtr create(void *data, GDExtensionBool notify) {
    (void)data; (void)notify;
    GDExtensionObjectPtr object = construct(&parent_name);
    set_instance(object, &class_name, object);
    return object;
}

static void destroy(void *data, GDExtensionClassInstancePtr instance) { (void)data; (void)instance; }

static void read_answer(Text *out) {
    char *answer = age_check_take();
    new_text(out, answer ? answer : "");
    free(answer);
}

static void call_ask(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr result, GDExtensionCallError *error) {
    (void)data; (void)self; (void)args; (void)count; (void)result; (void)error;
    age_check_ask();
}

static void ptr_ask(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstTypePtr *args, GDExtensionTypePtr result) {
    (void)data; (void)self; (void)args; (void)result;
    age_check_ask();
}

static void call_take(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr result, GDExtensionCallError *error) {
    (void)data; (void)self; (void)args; (void)count; (void)error;
    Text answer;
    read_answer(&answer);
    text_to_variant(result, &answer);
    free_text(&answer);
}

static void ptr_take(void *data, GDExtensionClassInstancePtr self, const GDExtensionConstTypePtr *args, GDExtensionTypePtr result) {
    (void)data; (void)self; (void)args;
    free_text(result);
    read_answer(result);
}

static void start(void *data, GDExtensionInitializationLevel level) {
    (void)data;
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    new_name(&class_name, "AgeCheck", 1);
    new_name(&parent_name, "RefCounted", 1);
    new_name(&ask_name, "ask", 1);
    new_name(&take_name, "take", 1);
    new_name(&no_name, "", 1);
    new_text(&no_text, "");
    GDExtensionClassCreationInfo6 info = {0};
    info.is_exposed = 1;
    info.create_instance_func = create;
    info.free_instance_func = destroy;
    register_class(library, &class_name, &parent_name, &info);

    GDExtensionClassMethodInfo ask = {0};
    ask.name = &ask_name;
    ask.call_func = call_ask;
    ask.ptrcall_func = ptr_ask;
    ask.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
    register_method(library, &class_name, &ask);

    GDExtensionPropertyInfo text = {GDEXTENSION_VARIANT_TYPE_STRING, &no_name, &no_name, 0, &no_text, 6};
    GDExtensionClassMethodInfo take = {0};
    take.name = &take_name;
    take.call_func = call_take;
    take.ptrcall_func = ptr_take;
    take.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
    take.has_return_value = 1;
    take.return_value_info = &text;
    register_method(library, &class_name, &take);
}

static void stop(void *data, GDExtensionInitializationLevel level) {
    (void)data;
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    unregister_class(library, &class_name);
    free_text(&no_text);
}

#ifdef _WIN32
__declspec(dllexport)
#endif
GDExtensionBool age_check_entry(GDExtensionInterfaceGetProcAddress get, GDExtensionClassLibraryPtr lib, GDExtensionInitialization *init) {
    library = lib;
    new_name = (GDExtensionInterfaceStringNameNewWithLatin1Chars)get("string_name_new_with_latin1_chars");
    new_text = (GDExtensionInterfaceStringNewWithUtf8Chars)get("string_new_with_utf8_chars");
    construct = (GDExtensionInterfaceClassdbConstructObject3)get("classdb_construct_object3");
    set_instance = (GDExtensionInterfaceObjectSetInstance)get("object_set_instance");
    register_class = (GDExtensionInterfaceClassdbRegisterExtensionClass6)get("classdb_register_extension_class6");
    register_method = (GDExtensionInterfaceClassdbRegisterExtensionClassMethod)get("classdb_register_extension_class_method");
    unregister_class = (GDExtensionInterfaceClassdbUnregisterExtensionClass)get("classdb_unregister_extension_class");
    text_to_variant = ((GDExtensionInterfaceGetVariantFromTypeConstructor)get("get_variant_from_type_constructor"))(GDEXTENSION_VARIANT_TYPE_STRING);
    free_text = ((GDExtensionInterfaceVariantGetPtrDestructor)get("variant_get_ptr_destructor"))(GDEXTENSION_VARIANT_TYPE_STRING);
    init->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    init->initialize = start;
    init->deinitialize = stop;
    return 1;
}
