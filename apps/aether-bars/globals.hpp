#pragma once
// Aether title bars for Hyprland. Derived from hyprbars (BSD 3-Clause, see LICENSE).
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/render/Texture.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/config/values/types/BoolValue.hpp>
#include <hyprland/src/config/values/types/IntValue.hpp>
#include <hyprland/src/config/values/types/FloatValue.hpp>
#include <hyprland/src/config/values/types/StringValue.hpp>
#include <hyprland/src/config/values/types/ColorValue.hpp>

inline HANDLE PHANDLE = nullptr;

class CAetherBar;

enum eButton : int { BTN_NONE = -1, BTN_CLOSE = 0, BTN_MAX = 1, BTN_MIN = 2, BTN_COUNT = 3 }; // from the right edge

struct SGlobalState {
    std::vector<WP<CAetherBar>> bars;
    uint32_t                  noBarRule = 0, topRule = 0, dragRule = 0;

    // Lua listens to these: hl.on("aetherbars.button", function(window, name) ... end)
    SP<Event::CEventBus::CCustomEvent> evButton, evHover, evZone, evDrop, evGrab;

    struct {
        SP<Config::Values::CColorValue>  bar, barInactive, text, textInactive, hover, closeHover;
        SP<Config::Values::CIntValue>    height, textSize, edge;
        SP<Config::Values::CBoolValue>   enabled, blur, title;
        SP<Config::Values::CFloatValue>  glass;
        SP<Config::Values::CStringValue> font;
    } config;

    CHyprSignalListener dragMotion, dragEnded;
    std::string         zone;           // snap zone under the pointer during a drag
    PHLWINDOWREF        dragged;
    Vector2D            dragFrom;       // where the pointer was when the drag began
    bool                loosened = false; // the window was already given its free size in this drag
};

inline UP<SGlobalState> g_state;
