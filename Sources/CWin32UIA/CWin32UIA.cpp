// UI Automation provider for one Win32 window (see include/CWin32UIA.h). Windows only.
//
// Each node is a COM object that implements the fragment-root, fragment, simple and invoke interfaces. All objects of
// one window share the same snapshot of the tree, guarded by a mutex; the snapshot is replaced by `adiga_uia_set_tree`.
// UI Automation calls arrive on the window's UI thread, which is initialised as a single-threaded apartment.

#include "CWin32UIA.h"

#if defined(_WIN32)

#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <objbase.h>
#include <oleauto.h>
#include <UIAutomation.h>
#include <UIAutomationCoreApi.h>
#include <wrl/client.h>
#include <wrl/implements.h>

#include <memory>
#include <mutex>
#include <string>
#include <vector>

namespace {

using Microsoft::WRL::ClassicCom;
using Microsoft::WRL::Make;
using Microsoft::WRL::RuntimeClass;
using Microsoft::WRL::RuntimeClassFlags;

// Roles, as the framework's `AccessibilityNode.Role` maps to them in Swift.
constexpr int32_t kRoleGroup = 0;
constexpr int32_t kRoleStaticText = 1;
constexpr int32_t kRoleButton = 2;

struct NodeData {
    int32_t id = 0;
    int32_t role = kRoleGroup;
    bool pressable = false;
    std::wstring name;
    std::wstring help;
    double x = 0;
    double y = 0;
    double width = 0;
    double height = 0;
    std::vector<int32_t> children;
    int32_t parent = -1;
};

// The state every node of one window shares. Nodes hold it by shared_ptr, so a node UI Automation still holds stays
// valid after the provider is destroyed.
struct Shared {
    HWND hwnd = nullptr;
    adiga_uia_press_fn onPress = nullptr;
    void* context = nullptr;
    std::mutex mutex;
    std::vector<NodeData> nodes;
};

CONTROLTYPEID controlType(int32_t role) {
    switch (role) {
        case kRoleStaticText: return UIA_TextControlTypeId;
        case kRoleButton: return UIA_ButtonControlTypeId;
        default: return UIA_PaneControlTypeId;
    }
}

// The node's rectangle in screen pixels: the frame is in logical points from the client origin.
UiaRect screenRect(const Shared& state, const NodeData& node) {
    double scale = static_cast<double>(GetDpiForWindow(state.hwnd)) / 96.0;
    POINT origin{0, 0};
    ClientToScreen(state.hwnd, &origin);
    UiaRect rect{};
    rect.left = origin.x + node.x * scale;
    rect.top = origin.y + node.y * scale;
    rect.width = node.width * scale;
    rect.height = node.height * scale;
    return rect;
}

class NodeProvider : public RuntimeClass<RuntimeClassFlags<ClassicCom>,
                                         IRawElementProviderFragmentRoot,
                                         IRawElementProviderFragment,
                                         IRawElementProviderSimple,
                                         IInvokeProvider> {
public:
    NodeProvider(std::shared_ptr<Shared> state, int32_t index) : state_(std::move(state)), index_(index) {}

    // IRawElementProviderSimple

    IFACEMETHODIMP get_ProviderOptions(ProviderOptions* ret) override {
        if (!ret) return E_POINTER;
        *ret = ProviderOptions_ServerSideProvider;
        return S_OK;
    }

    IFACEMETHODIMP GetPatternProvider(PATTERNID patternId, IUnknown** ret) override {
        if (!ret) return E_POINTER;
        *ret = nullptr;
        if (patternId == UIA_InvokePatternId && isPressable()) {
            static_cast<IInvokeProvider*>(this)->AddRef();
            *ret = static_cast<IInvokeProvider*>(this);
        }
        return S_OK;
    }

    IFACEMETHODIMP GetPropertyValue(PROPERTYID propertyId, VARIANT* ret) override {
        if (!ret) return E_POINTER;
        VariantInit(ret);
        std::unique_lock<std::mutex> lock(state_->mutex);
        const NodeData* node = nodeLocked();
        if (!node) return S_OK;
        switch (propertyId) {
            case UIA_ControlTypePropertyId:
                ret->vt = VT_I4;
                ret->lVal = controlType(node->role);
                break;
            case UIA_NamePropertyId:
                ret->vt = VT_BSTR;
                ret->bstrVal = SysAllocString(node->name.c_str());
                break;
            case UIA_HelpTextPropertyId:
                ret->vt = VT_BSTR;
                ret->bstrVal = SysAllocString(node->help.c_str());
                break;
            case UIA_AutomationIdPropertyId:
                ret->vt = VT_BSTR;
                ret->bstrVal = SysAllocString(L"");
                break;
            case UIA_IsControlElementPropertyId:
            case UIA_IsContentElementPropertyId:
            case UIA_IsEnabledPropertyId:
                ret->vt = VT_BOOL;
                ret->boolVal = VARIANT_TRUE;
                break;
            case UIA_IsKeyboardFocusablePropertyId:
            case UIA_HasKeyboardFocusPropertyId:
            case UIA_IsOffscreenPropertyId:
                ret->vt = VT_BOOL;
                ret->boolVal = VARIANT_FALSE;
                break;
            case UIA_BoundingRectanglePropertyId: {
                UiaRect rect = screenRect(*state_, *node);
                SAFEARRAY* values = SafeArrayCreateVector(VT_R8, 0, 4);
                if (!values) return E_OUTOFMEMORY;
                double items[4] = {rect.left, rect.top, rect.width, rect.height};
                for (LONG i = 0; i < 4; ++i) {
                    SafeArrayPutElement(values, &i, &items[i]);
                }
                ret->vt = VT_ARRAY | VT_R8;
                ret->parray = values;
                break;
            }
            default:
                break;
        }
        return S_OK;
    }

    IFACEMETHODIMP get_HostRawElementProvider(IRawElementProviderSimple** ret) override {
        if (!ret) return E_POINTER;
        *ret = nullptr;
        if (index_ == 0) {
            return UiaHostProviderFromHwnd(state_->hwnd, ret);
        }
        return S_OK;
    }

    // IRawElementProviderFragment

    IFACEMETHODIMP Navigate(NavigateDirection direction, IRawElementProviderFragment** ret) override {
        if (!ret) return E_POINTER;
        *ret = nullptr;
        int32_t target = -1;
        {
            std::unique_lock<std::mutex> lock(state_->mutex);
            const NodeData* node = nodeLocked();
            if (!node) return S_OK;
            switch (direction) {
                case NavigateDirection_Parent:
                    target = node->parent;
                    break;
                case NavigateDirection_FirstChild:
                    if (!node->children.empty()) target = node->children.front();
                    break;
                case NavigateDirection_LastChild:
                    if (!node->children.empty()) target = node->children.back();
                    break;
                case NavigateDirection_NextSibling:
                case NavigateDirection_PreviousSibling: {
                    if (node->parent < 0 || node->parent >= static_cast<int32_t>(state_->nodes.size())) break;
                    const std::vector<int32_t>& siblings = state_->nodes[node->parent].children;
                    for (size_t i = 0; i < siblings.size(); ++i) {
                        if (siblings[i] != index_) continue;
                        if (direction == NavigateDirection_NextSibling && i + 1 < siblings.size()) {
                            target = siblings[i + 1];
                        } else if (direction == NavigateDirection_PreviousSibling && i > 0) {
                            target = siblings[i - 1];
                        }
                        break;
                    }
                    break;
                }
                default:
                    break;
            }
        }
        if (target < 0) return S_OK;
        auto provider = Make<NodeProvider>(state_, target);
        *ret = provider.Detach();
        return S_OK;
    }

    IFACEMETHODIMP GetRuntimeId(SAFEARRAY** ret) override {
        if (!ret) return E_POINTER;
        *ret = nullptr;
        // The root may return nil, which UI Automation treats as the default. Other nodes need a stable id.
        if (index_ == 0) return S_OK;
        int32_t nodeId = 0;
        {
            std::unique_lock<std::mutex> lock(state_->mutex);
            const NodeData* node = nodeLocked();
            if (!node) return S_OK;
            nodeId = node->id;
        }
        SAFEARRAY* values = SafeArrayCreateVector(VT_I4, 0, 2);
        if (!values) return E_OUTOFMEMORY;
        LONG first = 0;
        LONG second = 1;
        int32_t parts[2] = {UiaAppendRuntimeId, nodeId + 1};
        SafeArrayPutElement(values, &first, &parts[0]);
        SafeArrayPutElement(values, &second, &parts[1]);
        *ret = values;
        return S_OK;
    }

    IFACEMETHODIMP get_BoundingRectangle(UiaRect* ret) override {
        if (!ret) return E_POINTER;
        std::unique_lock<std::mutex> lock(state_->mutex);
        const NodeData* node = nodeLocked();
        if (!node) return S_OK;
        *ret = screenRect(*state_, *node);
        return S_OK;
    }

    IFACEMETHODIMP GetEmbeddedFragmentRoots(SAFEARRAY** ret) override {
        if (!ret) return E_POINTER;
        *ret = nullptr;
        return S_OK;
    }

    IFACEMETHODIMP SetFocus() override { return S_OK; }

    IFACEMETHODIMP get_FragmentRoot(IRawElementProviderFragmentRoot** ret) override {
        if (!ret) return E_POINTER;
        auto root = Make<NodeProvider>(state_, 0);
        *ret = root.Detach();
        return S_OK;
    }

    // IRawElementProviderFragmentRoot

    IFACEMETHODIMP ElementProviderFromPoint(double, double, IRawElementProviderFragment** ret) override {
        if (!ret) return E_POINTER;
        *ret = nullptr;
        return S_OK;
    }

    IFACEMETHODIMP GetFocus(IRawElementProviderFragment** ret) override {
        if (!ret) return E_POINTER;
        *ret = nullptr;
        return S_OK;
    }

    // IInvokeProvider

    IFACEMETHODIMP Invoke() override {
        int32_t nodeId = 0;
        {
            std::unique_lock<std::mutex> lock(state_->mutex);
            const NodeData* node = nodeLocked();
            if (!node || !node->pressable) return S_OK;
            nodeId = node->id;
        }
        // Called without the lock, so the press handler may ask for the tree.
        if (state_->onPress) {
            state_->onPress(nodeId, state_->context);
        }
        return S_OK;
    }

private:
    // The node this object stands for, or nullptr when the index is no longer in the tree. Caller holds the lock.
    const NodeData* nodeLocked() const {
        if (index_ < 0 || index_ >= static_cast<int32_t>(state_->nodes.size())) return nullptr;
        return &state_->nodes[index_];
    }

    bool isPressable() {
        std::unique_lock<std::mutex> lock(state_->mutex);
        const NodeData* node = nodeLocked();
        return node && node->pressable;
    }

    std::shared_ptr<Shared> state_;
    int32_t index_;
};

}  // namespace

struct adiga_uia_provider {
    std::shared_ptr<Shared> state;
};

extern "C" {

void adiga_uia_initialize_thread(void) {
    CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
}

adiga_uia_provider* adiga_uia_create(void* hwnd, adiga_uia_press_fn on_press, void* context) {
    if (!hwnd) return nullptr;
    auto state = std::make_shared<Shared>();
    state->hwnd = static_cast<HWND>(hwnd);
    state->onPress = on_press;
    state->context = context;
    auto* provider = new adiga_uia_provider;
    provider->state = std::move(state);
    return provider;
}

void adiga_uia_destroy(adiga_uia_provider* provider) {
    delete provider;
}

void adiga_uia_set_tree(adiga_uia_provider* provider, const adiga_uia_node* nodes, int32_t count,
                        const uint16_t* text, int32_t text_length, const int32_t* children, int32_t children_length) {
    if (!provider) return;
    std::vector<NodeData> built;
    if (nodes && count > 0) {
        built.resize(static_cast<size_t>(count));
        for (int32_t i = 0; i < count; ++i) {
            const adiga_uia_node& source = nodes[i];
            NodeData& target = built[static_cast<size_t>(i)];
            target.id = source.id;
            target.role = source.role;
            target.pressable = source.pressable != 0;
            if (text && source.name_length > 0 && source.name_offset >= 0 &&
                source.name_offset + source.name_length <= text_length) {
                target.name.assign(reinterpret_cast<const wchar_t*>(text + source.name_offset),
                                   static_cast<size_t>(source.name_length));
            }
            if (text && source.help_length > 0 && source.help_offset >= 0 &&
                source.help_offset + source.help_length <= text_length) {
                target.help.assign(reinterpret_cast<const wchar_t*>(text + source.help_offset),
                                   static_cast<size_t>(source.help_length));
            }
            target.x = source.x;
            target.y = source.y;
            target.width = source.width;
            target.height = source.height;
            if (children && source.child_count > 0 && source.child_offset >= 0 &&
                source.child_offset + source.child_count <= children_length) {
                for (int32_t c = 0; c < source.child_count; ++c) {
                    int32_t child = children[source.child_offset + c];
                    if (child > 0 && child < count) {
                        target.children.push_back(child);
                    }
                }
            }
        }
        // Parents come from the child lists. An index that appears twice keeps its last parent.
        for (int32_t i = 0; i < count; ++i) {
            for (int32_t child : built[static_cast<size_t>(i)].children) {
                built[static_cast<size_t>(child)].parent = i;
            }
        }
    }
    std::lock_guard<std::mutex> lock(provider->state->mutex);
    provider->state->nodes = std::move(built);
}

int64_t adiga_uia_return_object(adiga_uia_provider* provider, uint64_t wparam, int64_t lparam) {
    if (!provider || static_cast<DWORD>(lparam) != static_cast<DWORD>(UiaRootObjectId)) {
        return 0;
    }
    auto root = Make<NodeProvider>(provider->state, 0);
    return static_cast<int64_t>(UiaReturnRawElementProvider(provider->state->hwnd, static_cast<WPARAM>(wparam),
                                                            static_cast<LPARAM>(lparam), root.Get()));
}

void adiga_uia_tree_changed(adiga_uia_provider* provider) {
    if (!provider) return;
    auto root = Make<NodeProvider>(provider->state, 0);
    UiaRaiseStructureChangedEvent(root.Get(), StructureChangeType_ChildrenInvalidated, nullptr, 0);
}

}  // extern "C"

#endif  // defined(_WIN32)
