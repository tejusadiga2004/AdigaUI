// CWin32UIA: a UI Automation provider for one Win32 window (E18 on Windows). The provider exposes the accessibility
// tree that the framework publishes, so Narrator and other UI Automation clients can read it and press its buttons.
//
// The tree is passed as a flat array, in depth-first order with the root at index 0. Child lists are indices into the
// array. Text is passed as UTF-16 in one buffer, and each node names its slice of it. Coordinates are logical points
// with the origin at the top left of the window's client area; the provider converts them with the window's DPI.
//
// Windows only: the implementation is compiled only on Windows. The header is plain C, so Swift can import it anywhere.

#ifndef CWIN32UIA_H
#define CWIN32UIA_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct adiga_uia_provider adiga_uia_provider;

/// One node of the flat tree.
typedef struct adiga_uia_node {
    int32_t id;             /// the framework's id, passed back to the press callback
    int32_t role;           /// 0 group (Pane), 1 static text (Text), 2 button (Button)
    int32_t pressable;      /// non-zero when UI Automation clients may invoke the node
    int32_t name_offset;    /// the label, as a slice of the text buffer
    int32_t name_length;
    int32_t help_offset;    /// the hint, as a slice of the text buffer
    int32_t help_length;
    double x;               /// frame in logical points, relative to the client area
    double y;
    double width;
    double height;
    int32_t child_offset;   /// the child indices, as a slice of the child buffer
    int32_t child_count;
} adiga_uia_node;

/// Called on the UI thread when a client invokes a pressable node. `context` is the pointer given to `create`.
typedef void (*adiga_uia_press_fn)(int32_t id, void* context);

/// Call once on each thread that runs UI Automation calls (the window's UI thread), before the first provider.
void adiga_uia_initialize_thread(void);

/// Creates the provider for the window `hwnd`. Returns nil on failure.
adiga_uia_provider* adiga_uia_create(void* hwnd, adiga_uia_press_fn on_press, void* context);

/// Destroys the provider object. Providers that UI Automation already holds keep working on their own snapshot.
void adiga_uia_destroy(adiga_uia_provider* provider);

/// Replaces the tree. `count` nodes (0 clears it); `text` and `children` are the buffers the nodes index into.
void adiga_uia_set_tree(adiga_uia_provider* provider, const adiga_uia_node* nodes, int32_t count,
                        const uint16_t* text, int32_t text_length, const int32_t* children, int32_t children_length);

/// Answers WM_GETOBJECT with the provider. Returns the LRESULT for the window procedure, or 0 when the request is not
/// for UI Automation.
int64_t adiga_uia_return_object(adiga_uia_provider* provider, uint64_t wparam, int64_t lparam);

/// Tells UI Automation clients that the tree changed.
void adiga_uia_tree_changed(adiga_uia_provider* provider);

#ifdef __cplusplus
}
#endif

#endif  // CWIN32UIA_H
