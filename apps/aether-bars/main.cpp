#define WLR_USE_UNSTABLE
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>
#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/desktop/view/window/WindowPresentation.hpp>
#include <hyprland/src/desktop/state/WindowState.hpp>
#include <hyprland/src/desktop/rule/windowRule/WindowRuleEffectContainer.hpp>
#include <hyprland/src/managers/input/InputManager.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/render/OpenGL.hpp>
#include <hyprland/src/layout/LayoutManager.hpp>
#include <hyprland/src/layout/supplementary/DragController.hpp>
#include <hyprland/src/state/MonitorState.hpp>
#include "bar.hpp"

extern "C" {
#include <lua.h>
#include <lauxlib.h>
}

void clearGlyphs();
void clearCopy();

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

static void addBar(PHLWINDOW w) {
    if (std::ranges::any_of(w->presentation().decorations(), [](const auto& d) { return d->getDisplayName() == "AetherBar"; }))
        return;
    auto bar    = makeShared<CAetherBar>(w);
    bar->m_self = bar;
    g_state->bars.emplace_back(bar);
    HyprlandAPI::addWindowDecoration(PHANDLE, w, std::move(bar));
}

// ---- dragging: which snap zone is the pointer in? Works for the bar and for Super+drag.

static std::string zoneAt(const Vector2D& p, const PHLMONITOR& m) {
    const double E = g_state->config.edge->value(), W = m->m_size.x, H = m->m_size.y;
    const double x = p.x - m->m_position.x, y = p.y - m->m_position.y;
    // An edge shared with another monitor is a passage, not a wall
    const auto   OPEN  = [&](double dx, double dy) {
        const auto N = State::monitorState()->query().vec(Vector2D{p.x + dx, p.y + dy}).run();
        return N && N != m && CBox{N->m_position, N->m_size}.containsPoint(Vector2D{p.x + dx, p.y + dy});
    };
    const bool   L = x <= E && !OPEN(-2 * E - 2, 0), R = x >= W - 1 - E && !OPEN(2 * E + 2, 0), T = y <= E && !OPEN(0, -2 * E - 2), B = y >= H - 1 - E && !OPEN(0, 2 * E + 2);
    const double CX = W * 0.08, CY = H * 0.16; // how far a corner reaches along its edges
    const bool   nl = x <= CX, nr = x >= W - CX, nt = y <= CY, nb = y >= H - CY;
    if ((L && nt) || (T && nl))
        return "tl";
    if ((R && nt) || (T && nr))
        return "tr";
    if ((L && nb) || (B && nl))
        return "bl";
    if ((R && nb) || (B && nr))
        return "br";
    return L ? "left" : R ? "right" : T ? "max" : "";
}

// A snapped or maximised window gets its own size back as soon as it is pulled away, under the pointer.
// Lua decides (aether-snap.lua); the drag then starts again from the new shape.
static void loosen() {
    if (!g_state)
        return;
    const auto& DC = g_layoutManager->dragController();
    const auto  T  = DC->target();
    if (!T || !T->window() || DC->mode() != MBIND_MOVE || T->window() != g_state->dragged.lock())
        return;
    const auto W   = T->window();
    const auto WAS = W->size(Desktop::View::IGeometric::GEOMETRIC_GOAL);
    (void)g_state->evGrab->emit({PHLWINDOWREF{W}, std::string{"move"}});
    if (!validMapped(W) || DC->target() != T || W->size(Desktop::View::IGeometric::GEOMETRIC_GOAL) == WAS)
        return;
    const bool GRAB = DC->exclusiveDeviceGrab();
    g_state->dragged.reset(); // this end is not a drop
    g_layoutManager->endDragTarget();
    g_layoutManager->beginDragTarget(T, MBIND_MOVE, std::nullopt, GRAB);
    g_state->dragged  = W;
    g_state->loosened = true;
}

static void onDragMotion() {
    const auto& DC = g_layoutManager->dragController();
    const auto  T  = DC->target();
    if (!T || !T->window())
        return;
    const auto MOUSE = g_pInputManager->getMouseCoordsInternal();
    if (g_state->dragged.lock() != T->window()) {
        g_state->dragFrom = MOUSE;
        g_state->loosened = false;
        if (DC->mode() != MBIND_MOVE)
            (void)g_state->evGrab->emit({PHLWINDOWREF{T->window()}, std::string{"resize"}});
    }
    g_state->dragged = T->window();
    if (DC->mode() == MBIND_MOVE && !g_state->loosened && T->window()->isFloating() && (MOUSE - g_state->dragFrom).size() > 8) {
        g_state->loosened = true;
        g_pEventLoopManager->doLater([] { loosen(); }); // not from inside the drag's own update
    }
    if (DC->mode() != MBIND_MOVE) {
        g_state->zone = "resize"; // only reported when it ends
        return;
    }
    const auto  P = g_pInputManager->getMouseCoordsInternal();
    const auto  M = State::monitorState()->query().vec(P).run();
    const auto  Z = M ? zoneAt(P, M) : std::string{};
    const auto  KEY = Z.empty() ? Z : Z + " " + M->m_name;
    if (KEY == g_state->zone)
        return;
    g_state->zone = KEY;
    (void)g_state->evZone->emit({PHLWINDOWREF{T->window()}, KEY});
}

static void onDragEnded() {
    const auto W    = g_state->dragged.lock();
    const auto ZONE = std::exchange(g_state->zone, std::string{});
    g_state->dragged.reset();
    if (W && validMapped(W))
        (void)g_state->evDrop->emit({PHLWINDOWREF{W}, ZONE});
}

// hl.plugin.aetherbars.drag() -> "move" | "resize" | nil, address
static int luaDrag(lua_State* L) {
    const auto& DC = g_layoutManager->dragController();
    const auto  T  = DC->target();
    if (!T || !T->window()) {
        lua_pushnil(L);
        return 1;
    }
    lua_pushstring(L, DC->mode() == MBIND_MOVE ? "move" : "resize");
    lua_pushstring(L, std::format("0x{:x}", reinterpret_cast<uintptr_t>(T->window().get())).c_str());
    return 2;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    PHANDLE = handle;
    if (std::string{__hyprland_api_get_hash()} != __hyprland_api_get_client_hash()) {
        HyprlandAPI::addNotification(PHANDLE, "Window buttons were built for another Hyprland version. Run: aether-shell bars", CHyprColor{1.0, 0.4, 0.4, 1.0}, 8000);
        throw std::runtime_error("[aetherbars] version mismatch");
    }

    using namespace Config::Values;
    using EV          = Event::CEventBus::CCustomEvent;
    g_state           = makeUnique<SGlobalState>();
    g_state->noBarRule = Desktop::Rule::windowEffects()->registerEffect("aetherbars:no_bar");
    g_state->topRule   = Desktop::Rule::windowEffects()->registerEffect("aetherbars:top");
    g_state->dragRule  = Desktop::Rule::windowEffects()->registerEffect("aetherbars:drag");

    auto& c        = g_state->config;
    c.enabled      = makeShared<CBoolValue>("plugin:aetherbars:enabled", "Show window buttons", true);
    c.title        = makeShared<CBoolValue>("plugin:aetherbars:title", "Show a separate title bar", false);
    c.glass        = makeShared<CFloatValue>("plugin:aetherbars:glass", "Opacity of the floating button backing", 0.55F, SFloatValueOptions{.min = 0.F, .max = 1.F});
    c.blur         = makeShared<CBoolValue>("plugin:aetherbars:blur", "Blur behind the bar", true);
    c.height       = makeShared<CIntValue>("plugin:aetherbars:height", "Bar height", 32);
    c.textSize     = makeShared<CIntValue>("plugin:aetherbars:text_size", "Title size", 10);
    c.edge         = makeShared<CIntValue>("plugin:aetherbars:edge", "How close to a screen edge a drag snaps", 6);
    c.font         = makeShared<CStringValue>("plugin:aetherbars:font", "Title font", "Inter");
    c.bar          = makeShared<CColorValue>("plugin:aetherbars:col.bar", "Focused bar", 0x99141416);
    c.barInactive  = makeShared<CColorValue>("plugin:aetherbars:col.bar_inactive", "Unfocused bar", 0x80141416);
    c.text         = makeShared<CColorValue>("plugin:aetherbars:col.text", "Title and icons", 0xfff4f4f5);
    c.textInactive = makeShared<CColorValue>("plugin:aetherbars:col.text_inactive", "Title and icons, unfocused", 0xff95959c);
    c.hover        = makeShared<CColorValue>("plugin:aetherbars:col.hover", "Button hover", 0x26ffffff);
    c.closeHover   = makeShared<CColorValue>("plugin:aetherbars:col.close", "Close button hover", 0xd9d9484f);
    for (const SP<IValue>& v : std::initializer_list<SP<IValue>>{c.enabled, c.title, c.glass, c.blur, c.height, c.textSize, c.edge, c.font, c.bar, c.barInactive, c.text, c.textInactive, c.hover, c.closeHover})
        HyprlandAPI::addConfigValueV2(PHANDLE, v);

    g_state->evButton = makeShared<EV>("aetherbars.button", std::vector<EV::eType>{EV::TYPE_WINDOW, EV::TYPE_STRING});
    g_state->evHover  = makeShared<EV>("aetherbars.hover", std::vector<EV::eType>{EV::TYPE_WINDOW, EV::TYPE_BOOL, EV::TYPE_DOUBLE, EV::TYPE_DOUBLE});
    g_state->evZone   = makeShared<EV>("aetherbars.zone", std::vector<EV::eType>{EV::TYPE_WINDOW, EV::TYPE_STRING});
    g_state->evDrop   = makeShared<EV>("aetherbars.drop", std::vector<EV::eType>{EV::TYPE_WINDOW, EV::TYPE_STRING});
    g_state->evGrab   = makeShared<EV>("aetherbars.grab", std::vector<EV::eType>{EV::TYPE_WINDOW, EV::TYPE_STRING});
    for (const auto& e : {g_state->evButton, g_state->evHover, g_state->evZone, g_state->evDrop, g_state->evGrab})
        HyprlandAPI::addEvent(PHANDLE, e);
    HyprlandAPI::addLuaFunction(PHANDLE, "aetherbars", "drag", ::luaDrag);

    static auto P1 = Event::bus()->m_events.window.open.listen([](PHLWINDOW w) { addBar(w); });
    static auto P2 = Event::bus()->m_events.window.updateRules.listen([](PHLWINDOW w) {
        for (auto& b : g_state->bars)
            if (b && b->owner() == w)
                b->updateRules();
    });
    static auto P3 = Event::bus()->m_events.config.reloaded.listen([] {
        // A reload makes a new Lua event handler that only knows events announced after it
        for (const auto& e : {g_state->evButton, g_state->evHover, g_state->evZone, g_state->evDrop, g_state->evGrab})
            Event::bus()->m_events.pluginEventAdded.emit(e);
        clearGlyphs();
        for (auto& b : g_state->bars)
            if (b)
                b->refresh();
    });
    static auto P4 = Event::bus()->m_events.window.active.listen([](PHLWINDOW, Desktop::eFocusReason) {
        for (auto& b : g_state->bars)
            if (b) {
                b->checkHover();
                b->damageEntire();
            }
    });
    const auto& DC      = g_layoutManager->dragController();
    g_state->dragMotion = DC->m_events.motion.listen([] { onDragMotion(); });
    g_state->dragEnded  = DC->m_events.ended.listen([] { onDragEnded(); });

    for (auto& w : Desktop::windowState()->windows())
        if (!w->isHidden() && validMapped(w))
            addBar(w);

    HyprlandAPI::reloadConfig();
    return {"aetherbars", "Floating window buttons with minimise, maximise and close, and edge snapping", "Aether desktop, from hyprbars by Vaxry", "1.1"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_state->dragMotion.reset();
    g_state->dragEnded.reset();
    // Hyprland keeps custom events after an unload and would free them through code that is gone
    for (auto* e : {&g_state->evButton, &g_state->evHover, &g_state->evZone, &g_state->evDrop, &g_state->evGrab}) {
        (void)Event::bus()->removePluginEvent((*e)->m_name);
        e->reset();
    }
    for (auto& m : State::monitorState()->monitors())
        m->m_scheduledRecalc = true;
    g_pHyprRenderer->context().m_pass.removeAllOfType("CAetherBarPass");
    Desktop::Rule::windowEffects()->unregisterEffect(g_state->noBarRule);
    Desktop::Rule::windowEffects()->unregisterEffect(g_state->topRule);
    Desktop::Rule::windowEffects()->unregisterEffect(g_state->dragRule);
    clearGlyphs();
    Render::GL::g_pHyprOpenGL->makeEGLCurrent();
    clearCopy();
}
