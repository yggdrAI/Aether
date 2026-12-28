// Aether Capture's eye: tells which windows, menus and panels are on the screen, and in which order.
// It only answers when asked ("hyprctl aether-capture-see"). It changes nothing, draws nothing and listens to nothing.
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/desktop/state/WindowState.hpp>
#include <hyprland/src/desktop/state/LayerState.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/desktop/view/window/WindowBackend.hpp>
#include <hyprland/src/desktop/view/window/WindowPresentation.hpp>
#include <hyprland/src/desktop/view/LayerSurface.hpp>
#include <hyprland/src/desktop/view/Popup.hpp>
#include <hyprland/src/desktop/view/WLSurface.hpp>
#include <hyprland/src/protocols/core/Compositor.hpp>
#include <hyprland/src/protocols/XDGShell.hpp>
#include <format>

static HANDLE                    PHANDLE = nullptr;
static SP<IPC::Socket1::SCommand> command;

static std::string plain(const std::string& s) { // names may be anything a program likes
    std::string o;
    for (unsigned char c : s.substr(0, 200)) { if (c >= 0x20 && c != '"' && c != '\\') o += c; }
    return o;
}
static std::string box(const CBox& b) { return std::format("\"x\":{:.0f},\"y\":{:.0f},\"w\":{:.0f},\"h\":{:.0f}", b.x, b.y, b.w, b.h); }

static void popups(const SP<Desktop::View::CPopup>& head, const std::string& owner, std::string& out) {
    if (!head) return;
    head->breadthfirst([&](SP<Desktop::View::CPopup> p, void*) {
        if (!p || p == head || p->inert() || !p->mapped()) return;
        auto AT = p->coordsGlobal(); auto SIZE = p->size();
        if (const auto R = p->resource(); R && R->m_role && R->m_role->role() == SURFACE_ROLE_XDG_SHELL) { // without the shadow the program draws around it
            const auto X = static_cast<CXDGSurfaceRole*>(R->m_role.get())->m_xdgSurface.lock();
            if (X && X->m_current.geometry.w > 0 && X->m_current.geometry.h > 0) { AT = AT + X->m_current.geometry.pos(); SIZE = X->m_current.geometry.size(); }
        }
        if (SIZE.x < 4 || SIZE.y < 4) return;
        out += std::format("{}{{{},\"owner\":\"{}\"}}", out.empty() ? "" : ",", box({AT, SIZE}), owner);
    }, nullptr);
}

static std::string look() {
    std::string wins, pops, lays;
    for (const auto& w : Desktop::windowState()->windows()) { // the lowest one first
        if (!w || !w->mapped()) continue;
        const auto& B = w->backend(); const auto T = B.traits(); const auto ID = std::format("{:x}", reinterpret_cast<uintptr_t>(w.get()));
        wins += std::format("{}{{\"address\":\"0x{}\",\"child\":{},\"modal\":{},\"bare\":{},\"round\":{:.0f}}}", wins.empty() ? "" : ",", ID, B.parent() != nullptr || T.transient, T.modal, T.overrideRedirect, w->presentation().rounding());
        popups(w->popupHead(), "0x" + ID, pops);
    }
    for (const auto& l : Desktop::layerState()->layers()) {
        if (!l || !l->mapped()) continue;
        std::string part; const auto S = l->wlSurface() ? l->wlSurface()->resource() : nullptr;
        if (S && !S->m_current.inputIsInfinite) { int n = 0; S->m_current.effectiveInputRegion().forEachRect([&](const auto& r) { if (n++ < 40) part += std::format("{}[{},{},{},{}]", part.empty() ? "" : ",", r.x1, r.y1, r.x2 - r.x1, r.y2 - r.y1); }); part = "[" + part + "]"; }
        lays += std::format("{}{{{},\"level\":{},\"covered\":{},\"name\":\"{}\",\"input\":{}}}", lays.empty() ? "" : ",", box(l->m_geometry), l->m_layer, l->m_monitor && l->isHiddenByFullscreen(l->m_monitor.lock()), plain(l->m_namespace), part.empty() ? "null" : part);
        popups(l->popupHead(), plain(l->m_namespace), pops);
    }
    return std::format("{{\"windows\":[{}],\"popups\":[{}],\"layers\":[{}]}}", wins, pops, lays);
}

APICALL EXPORT std::string PLUGIN_API_VERSION() { return HYPRLAND_API_VERSION; }
APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    PHANDLE = handle;
    if (std::string{__hyprland_api_get_hash()} != __hyprland_api_get_client_hash()) throw std::runtime_error("[aether-see] built for another Hyprland");
    command = HyprlandAPI::registerHyprCtlCommand(PHANDLE, {.name = "aether-capture-see", .match = IPC::Socket1::COMMAND_MATCH_EXACT, .handler = [](const IPC::Socket1::SRequest&) -> IPC::Socket1::SResponse {
        try { return look(); } catch (...) { return "{}"; }
    }});
    return {"aether-see", "Tells Aether Capture where windows, menus and panels are", "Aether Capture", "1.0"};
}
APICALL EXPORT void PLUGIN_EXIT() { if (command) HyprlandAPI::unregisterHyprCtlCommand(PHANDLE, command); command.reset(); }
