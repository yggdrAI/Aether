#include "bar.hpp"

#include <hyprland/src/Compositor.hpp>
#include <hyprland/src/desktop/state/FocusState.hpp>
#include <hyprland/src/desktop/state/WindowState.hpp>
#include <hyprland/src/desktop/state/LayerState.hpp>
#include <hyprland/src/desktop/state/ViewHitTester.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/desktop/view/window/WindowPresentation.hpp>
#include <hyprland/src/desktop/view/LayerSurface.hpp>
#include <hyprland/src/helpers/MiscFunctions.hpp>
#include <hyprland/src/managers/SeatManager.hpp>
#include <hyprland/src/managers/input/InputManager.hpp>
#include <hyprland/src/managers/fullscreen/FullscreenController.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/config/ConfigManager.hpp>
#include <hyprland/src/config/shared/animation/AnimationTree.hpp>
#include <hyprland/src/animation/AnimationManager.hpp>
#include <hyprland/src/protocols/LayerShell.hpp>
#include <hyprland/src/protocols/XDGShell.hpp>
#include <hyprland/src/protocols/core/Compositor.hpp>
#include <hyprland/src/layout/LayoutManager.hpp>
#include <hyprland/src/layout/supplementary/DragController.hpp>

#include <hyprland/src/render/gl/GLFramebuffer.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>
#include <hyprland/src/pointer/cursor/CursorShapeOverrideController.hpp>

#include <cairo/cairo.h>
#include <linux/input-event-codes.h>
#include <map>

using namespace Render::GL;

// ---- buttons: size and place, in logical pixels
static constexpr double BTN_W = 34, BTN_PAD = 5, ICON = 10;
static constexpr double AREA_W = static_cast<int>(BTN_COUNT) * BTN_W + BTN_PAD; // cluster width, from the right edge

static CHyprColor color(const SP<Config::Values::CColorValue>& v) {
    return CHyprColor{sc<uint64_t>(v->value())};
}
static CHyprColor mix(const CHyprColor& a, const CHyprColor& b, float t) {
    return CHyprColor{sc<float>(a.r + (b.r - a.r) * t), sc<float>(a.g + (b.g - a.g) * t), sc<float>(a.b + (b.b - a.b) * t), sc<float>(a.a + (b.a - a.a) * t)};
}

// Thin line icons drawn once per size, tone and shape, then reused by every window
enum eGlyph { G_CLOSE, G_MAX, G_RESTORE, G_MIN };
static std::map<std::tuple<int, int, uint32_t>, SP<Render::ITexture>> glyphs;

void clearGlyphs() {
    glyphs.clear();
}

static SP<Render::ITexture> glyph(eGlyph g, float scale, const CHyprColor& c) {
    const int  px  = std::max(1, sc<int>(std::ceil((ICON + 4) * scale)));
    const auto KEY = std::make_tuple(sc<int>(g), px, sc<uint32_t>(c.getAsHex()));
    if (auto it = glyphs.find(KEY); it != glyphs.end() && it->second && it->second->m_texID != 0)
        return it->second;
    if (glyphs.size() > 96) // colours change with the wallpaper; do not collect old ones
        glyphs.clear();

    const auto SURF = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, px, px);
    const auto CR   = cairo_create(SURF);
    cairo_scale(CR, scale, scale);
    cairo_translate(CR, 2, 2);
    cairo_set_source_rgba(CR, c.r, c.g, c.b, c.a);
    cairo_set_line_width(CR, 1.1);
    cairo_set_line_cap(CR, CAIRO_LINE_CAP_ROUND);
    cairo_set_line_join(CR, CAIRO_LINE_JOIN_ROUND);
    const auto RRECT = [&](double x, double y, double w, double h, double r) {
        cairo_new_sub_path(CR);
        cairo_arc(CR, x + w - r, y + r, r, -M_PI / 2, 0);
        cairo_arc(CR, x + w - r, y + h - r, r, 0, M_PI / 2);
        cairo_arc(CR, x + r, y + h - r, r, M_PI / 2, M_PI);
        cairo_arc(CR, x + r, y + r, r, M_PI, 3 * M_PI / 2);
        cairo_close_path(CR);
    };
    switch (g) {
        case G_CLOSE:
            cairo_move_to(CR, 0.8, 0.8);
            cairo_line_to(CR, ICON - 0.8, ICON - 0.8);
            cairo_move_to(CR, ICON - 0.8, 0.8);
            cairo_line_to(CR, 0.8, ICON - 0.8);
            break;
        case G_MAX: RRECT(0.5, 0.5, ICON - 1, ICON - 1, 1.8); break;
        case G_RESTORE:
            RRECT(0.5, 2.5, 7, 7, 1.6);
            cairo_move_to(CR, 3, 0.5);
            cairo_line_to(CR, 7.7, 0.5);
            cairo_arc(CR, 7.7, 2.3, 1.8, -M_PI / 2, 0);
            cairo_line_to(CR, 9.5, 7);
            break;
        case G_MIN:
            cairo_move_to(CR, 0.5, 5.5);
            cairo_line_to(CR, ICON - 0.5, 5.5);
            break;
    }
    cairo_stroke(CR);
    cairo_surface_flush(SURF);
    auto tex = g_pHyprRenderer->createTexture(SURF);
    cairo_destroy(CR);
    cairo_surface_destroy(SURF);
    glyphs[KEY] = tex;
    return tex;
}

// ---- what is behind the buttons
// Without a bar the icons sit straight on the app, which can be any colour. Now and then the bar
// copies that corner as the app drew it, before its own icons, and picks light or dark icons.
// The copy is fetched a moment later, so the graphics card is never waited for.

static constexpr auto LOOK_EVERY = std::chrono::milliseconds(350), LOOK_FETCH = std::chrono::milliseconds(25);
static GLuint         copyFB = 0, copyTex = 0;
static int            copyW = 0, copyH = 0;

void clearCopy() {
    if (copyFB)
        glDeleteFramebuffers(1, &copyFB);
    if (copyTex)
        glDeleteTextures(1, &copyTex);
    copyFB = copyTex = 0;
    copyW = copyH = 0;
}

static float luminance(const uint8_t* p) {
    const auto F = [](uint8_t v) {
        const float X = v / 255.F;
        return X <= 0.04045F ? X / 12.92F : std::pow((X + 0.055F) / 1.055F, 2.4F);
    };
    return 0.2126F * F(p[0]) + 0.7152F * F(p[1]) + 0.0722F * F(p[2]);
}
static float contrast(float a, float b) {
    return (std::max(a, b) + 0.05F) / (std::min(a, b) + 0.05F);
}

void CAetherBar::look(Render::CRenderContext& ctx, const CBox& area, PHLMONITOR mon) {
    if (ctx.m_mode != Render::RENDER_MODE_NORMAL || ctx.m_renderingSnapshot || mon->m_transform != WL_OUTPUT_TRANSFORM_NORMAL || m_fetching)
        return;
    const auto NOW = Time::steadyNow();
    if (NOW - m_lookedAt < LOOK_EVERY) {
        if (!m_timer->armed())
            m_timer->updateTimeout(LOOK_EVERY); // this change is looked at too, once it settles
        return;
    }
    const int  W = area.w, H = area.h;
    const auto FB = dynamicPointerCast<CGLFramebuffer>(ctx.m_data.currentFB);
    if (!FB || W < 8 || H < 8 || area.x < 0 || area.y < 0 || area.x + W > mon->m_pixelSize.x || area.y + H > mon->m_pixelSize.y)
        return;
    // Where nothing was repainted the old icons are still there: ask for a full repaint first
    CRegion missing{area};
    missing.subtract(ctx.m_data.damage);
    if (!missing.empty()) {
        if (!m_timer->armed())
            m_timer->updateTimeout(LOOK_FETCH);
        return;
    }

    GLint readFB = 0, drawFB = 0, tex = 0, pack = 0;
    glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &readFB);
    glGetIntegerv(GL_DRAW_FRAMEBUFFER_BINDING, &drawFB);
    glGetIntegerv(GL_TEXTURE_BINDING_2D, &tex);
    glGetIntegerv(GL_PIXEL_PACK_BUFFER_BINDING, &pack);
    if (!copyFB || copyW < W || copyH < H) {
        clearCopy();
        copyW = W, copyH = H;
        glGenTextures(1, &copyTex);
        glBindTexture(GL_TEXTURE_2D, copyTex);
        glTexStorage2D(GL_TEXTURE_2D, 1, GL_RGBA8, copyW, copyH);
        glGenFramebuffers(1, &copyFB);
        glBindFramebuffer(GL_DRAW_FRAMEBUFFER, copyFB);
        glFramebufferTexture2D(GL_DRAW_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, copyTex, 0);
        glBindTexture(GL_TEXTURE_2D, tex);
    }
    g_pHyprOpenGL->setCapStatus(GL_SCISSOR_TEST, false);
    glBindFramebuffer(GL_READ_FRAMEBUFFER, FB->getFBID());
    glBindFramebuffer(GL_DRAW_FRAMEBUFFER, copyFB);
    glBlitFramebuffer(area.x, area.y, area.x + W, area.y + H, 0, 0, W, H, GL_COLOR_BUFFER_BIT, GL_NEAREST);
    glBindFramebuffer(GL_READ_FRAMEBUFFER, copyFB);
    if (!m_pbo)
        glGenBuffers(1, &m_pbo);
    glBindBuffer(GL_PIXEL_PACK_BUFFER, m_pbo);
    glBufferData(GL_PIXEL_PACK_BUFFER, W * H * 4, nullptr, GL_STREAM_READ);
    glReadPixels(0, 0, W, H, GL_RGBA, GL_UNSIGNED_BYTE, nullptr);
    glBindBuffer(GL_PIXEL_PACK_BUFFER, pack);
    glBindFramebuffer(GL_READ_FRAMEBUFFER, readFB);
    glBindFramebuffer(GL_DRAW_FRAMEBUFFER, drawFB);

    m_lookedAt = NOW;
    m_fetching = W * H;
    m_timer->updateTimeout(LOOK_FETCH);
}

void CAetherBar::onTimer() {
    if (!m_fetching) { // a change arrived too soon after the last look
        damageEntire();
        return;
    }
    const int N = std::exchange(m_fetching, 0);
    g_pHyprOpenGL->makeEGLCurrent();
    std::vector<float> lum;
    lum.reserve(N);
    std::array<std::array<int, 256>, 3> tally = {}; // how often each value occurs, for the colour around the buttons
    GLint pack = 0;
    glGetIntegerv(GL_PIXEL_PACK_BUFFER_BINDING, &pack);
    glBindBuffer(GL_PIXEL_PACK_BUFFER, m_pbo);
    if (const auto* P = sc<const uint8_t*>(glMapBufferRange(GL_PIXEL_PACK_BUFFER, 0, N * 4, GL_MAP_READ_BIT))) {
        for (int i = 0; i < N; ++i)
            lum.push_back(luminance(P + i * 4));
        for (int i = 0; m_cover && i < N; ++i)
            for (int k = 0; k < 3; ++k)
                ++tally[k][P[i * 4 + k]];
        glUnmapBuffer(GL_PIXEL_PACK_BUFFER);
    }
    glBindBuffer(GL_PIXEL_PACK_BUFFER, pack);
    if (lum.empty())
        return;

    std::ranges::sort(lum);
    if (m_cover) {
        const auto MOST = [&](int k) { return sc<float>(std::ranges::max_element(tally[k]) - tally[k].begin()) / 255.F; };
        const auto NOW  = CHyprColor{MOST(0), MOST(1), MOST(2), 1.F};
        if (!m_backKnown || NOW != m_back) {
            m_back = NOW, m_backKnown = true;
            damageEntire();
        }
    }
    const float MID   = lum[N / 2];
    const float LIGHT = contrast(0.91F, lum[N * 9 / 10]), DARK = contrast(0.008F, lum[N / 10]); // what nine tenths reach
    // Stay with what is shown unless the other is clearly better, so nothing flickers
    const bool  WAS  = m_dark->goal() > 0.5F;
    const bool  IS   = WAS ? !(LIGHT > DARK * 1.25F) : DARK > LIGHT * 1.25F;
    const bool  BACK = m_veil->goal() > 0.5F;
    const auto  BUSY = m_cover ? 0 : std::ranges::count_if(lum, [MID](float l) { return contrast(l, MID) > 1.6F; });
    const bool  VEIL = !m_cover && (BUSY > N * (BACK ? 0.012F : 0.02F) || (IS ? DARK : LIGHT) < (BACK ? 4.5F : 3.8F));
    if (IS != WAS)
        *m_dark = IS ? 1.F : 0.F;
    if (VEIL != BACK)
        *m_veil = VEIL ? 1.F : 0.F;
}

// ---- life cycle

CAetherBar::CAetherBar(PHLWINDOW w) : IHyprWindowDecoration(w), m_window(w) {
    if (const auto M = w->m_monitor.lock())
        M->m_scheduledRecalc = true;

    m_onButton = Event::bus()->m_events.input.mouse.button.listen([this](IPointer::SButtonEvent e, Event::SCallbackInfo& info) { mouseButton(info, e); });
    m_onMove   = Event::bus()->m_events.input.mouse.move.listen([this](Vector2D, Event::SCallbackInfo& info) { mouseMove(info); });

    if (const auto S = w->wlSurface() ? w->wlSurface()->resource() : nullptr; S && S->m_role && S->m_role->role() == SURFACE_ROLE_XDG_SHELL)
        if (const auto X = sc<CXDGSurfaceRole*>(S->m_role.get())->m_xdgSurface.lock(); X && X->m_toplevel)
            m_onState = X->m_toplevel->m_events.stateChanged.listen([this, T = X->m_toplevel] {
                if (T && T->m_state.requestsMaximize.has_value())
                    maximizeAsked();
            });

    const auto ANIMATE = [&](PHLANIMVAR<float>& v) {
        Animation::mgr()->createAnimation(0.F, v, Config::animationTree()->getAnimationPropertyConfig("fadeSwitch"), w, AVARDAMAGE_NONE);
        v->setUpdateCallback([this](auto) { damageEntire(); });
    };
    for (auto& g : m_glow)
        ANIMATE(g);
    ANIMATE(m_dark);
    ANIMATE(m_veil);
    m_timer = makeShared<CEventLoopTimer>(std::nullopt, [this](SP<CEventLoopTimer>, void*) { onTimer(); }, nullptr);
    g_pEventLoopManager->addTimer(m_timer);
    updateRules();
}

CAetherBar::~CAetherBar() {
    m_timer->cancel();
    if (g_pEventLoopManager)
        g_pEventLoopManager->removeTimer(m_timer);
    releaseCursor();
    if (m_pbo && g_pHyprOpenGL) {
        g_pHyprOpenGL->makeEGLCurrent();
        glDeleteBuffers(1, &m_pbo);
    }
    if (g_state)
        std::erase_if(g_state->bars, [this](const auto& b) { return !b || b.get() == this; });
}

bool CAetherBar::shown() {
    return g_state->config.enabled->value() && !m_hidden;
}

bool CAetherBar::titleBar() {
    return g_state->config.title->value();
}

SDecorationPositioningInfo CAetherBar::getPositioningInfo() {
    SDecorationPositioningInfo info;
    const bool                 TITLE = titleBar();
    info.policy         = m_hidden ? DECORATION_POSITION_ABSOLUTE : DECORATION_POSITION_STICKY;
    info.edges          = DECORATION_EDGE_TOP;
    info.priority       = 10005; // inside the border, so the border frames bar and window as one
    info.reserved       = TITLE; // without a title bar the window's own content reaches the top edge
    info.desiredExtents = {{0, TITLE ? sc<int>(g_state->config.height->value()) : 0}, {0, 0}};
    return info;
}

void CAetherBar::onPositioningReply(const SDecorationPositioningReply& reply) {
    m_resized  = m_resized || reply.assignedGeometry.size() != m_assigned.size();
    m_assigned = reply.assignedGeometry;
}

CBox CAetherBar::boxGlobal() {
    if (!validMapped(m_window))
        return {};
    const auto WS = m_window->m_workspace;
    if (!titleBar()) { // inside the window, so follow it as it is right now, also while it is moving or resizing
        const auto AT = m_window->position(Desktop::View::IGeometric::GEOMETRIC_CURRENT) + (WS && !(m_window->m_state & Desktop::View::WINDOW_STATE_PINNED) ? WS->m_renderOffset->value() : Vector2D());
        return {AT.x, AT.y, m_window->size(Desktop::View::IGeometric::GEOMETRIC_CURRENT).x, rowHeight()};
    }
    CBox box = m_assigned;
    box.translate(g_pDecorationPositioner->getEdgeDefinedPoint(DECORATION_EDGE_TOP, m_window.lock()));
    return box.translate(WS && !(m_window->m_state & Desktop::View::WINDOW_STATE_PINNED) ? WS->m_renderOffset->value() : Vector2D());
}

double CAetherBar::rowHeight() {
    return g_state->config.height->value() + m_top;
}

// The part that is drawn: all of a title bar, otherwise just the buttons
CBox CAetherBar::areaGlobal() {
    auto box = boxGlobal();
    if (!titleBar() && box.w > AREA_W) {
        box.x += box.w - AREA_W;
        box.w = AREA_W;
    }
    return m_window ? box.translate(m_window->presentation().floatingOffset()) : box;
}

void CAetherBar::damageEntire() {
    if (validMapped(m_window))
        g_pHyprRenderer->damageBox(areaGlobal().expand(2));
}

void CAetherBar::refresh() {
    m_title = nullptr;
    g_pDecorationPositioner->repositionDeco(this);
    damageEntire();
}

void CAetherBar::updateRules() {
    const auto W = m_window.lock();
    if (!W)
        return;
    const bool WAS   = m_hidden;
    const auto& PROPS = W->m_ruleApplicator->m_otherProps.props;
    const auto  GET   = [&](uint32_t rule) { return PROPS.contains(rule) ? PROPS.at(rule)->effect : std::string{}; };
    const auto  NO    = GET(g_state->noBarRule);
    // "dialogs": only windows that belong to another one, whose toolkit gives them their own close button
    m_hidden          = NO == "dialogs" ? W->backend().parent() != nullptr : truthy(NO);
    // "cover": the app draws its own in the same place and cannot be told not to
    m_cover           = !titleBar() && NO == "cover";
    m_hidden          = m_hidden && !m_cover;
    const auto DRAG   = GET(g_state->dragRule);
    m_drag            = DRAG == "0" || m_cover ? DRAG_NONE : DRAG == "move" ? DRAG_MOVE : DRAG_FULL;
    const auto TOP    = GET(g_state->topRule);
    m_top             = !titleBar() && !TOP.empty() && std::ranges::all_of(TOP, [](char c) { return c >= '0' && c <= '9'; }) ? std::min(40, std::atoi(TOP.substr(0, 4).c_str())) : 0;
    damageEntire();
    if (WAS != m_hidden)
        g_pDecorationPositioner->repositionDeco(this);
}

// ---- pointer

Vector2D CAetherBar::cursor() {
    return g_pInputManager->getMouseCoordsInternal() - boxGlobal().pos();
}

CBox CAetherBar::buttonBox(int i, double width) {
    const double H = g_state->config.height->value();
    return {width - BTN_PAD - (i + 1) * BTN_W, 4.0 + m_top, BTN_W, H - 8};
}

int CAetherBar::buttonAt(const Vector2D& p) {
    const double W = boxGlobal().w, H = rowHeight();
    if (p.y < 0 || p.y >= H || p.x < (titleBar() ? 0 : W - AREA_W) || p.x >= W)
        return BTN_NONE;
    for (int i = 0; i < BTN_COUNT; ++i) {
        const auto B = buttonBox(i, W);
        // the close button reaches into the corner, so throwing the pointer there hits it
        if (B.x >= 0 && p.x >= B.x && p.x < (i == BTN_CLOSE ? W : B.x + B.w))
            return i;
    }
    return BTN_NONE;
}

// Is the pointer on this window's bar, with nothing on top of it?
bool CAetherBar::inputIsMine() {
    return shown() && reachable();
}
bool CAetherBar::reachable() {
    if (!validMapped(m_window) || g_pCompositor->m_isShuttingDown)
        return false;
    if (g_pSeatManager->m_seatGrab && !g_pSeatManager->m_seatGrab->accepts(m_window->wlSurface()->resource()))
        return false;
    if (Fullscreen::controller()->isFullscreen(m_window.lock(), Fullscreen::FSMODE_FULLSCREEN))
        return false;

    const auto              MOUSE = g_pInputManager->getMouseCoordsInternal();
    Desktop::CViewHitTester hit{*Desktop::viewState()};
    if (hit.windowAt(MOUSE, Desktop::View::RESERVED_EXTENTS | Desktop::View::INPUT_EXTENTS | Desktop::View::ALLOW_FLOATING) != m_window)
        return false;

    if (m_window->hasPopupAt(MOUSE)) // a menu hanging over the buttons
        return false;

    const auto M = m_window->m_monitor.lock();
    if (!M)
        return false;
    PHLLS    layer = nullptr;
    Vector2D at;
    for (const auto L : {ZWLR_LAYER_SHELL_V1_LAYER_TOP, ZWLR_LAYER_SHELL_V1_LAYER_OVERLAY}) {
        hit.layerSurfaceAt(MOUSE, &M->m_layerSurfaceLayers[L], &at, &layer);
        if (layer)
            return false;
    }
    return true;
}

static const CAetherBar* cursorOwner = nullptr; // every window hears every movement: only the one that set the shape clears it
void CAetherBar::takeCursor(const std::string& shape) {
    cursorOwner = this;
    Pointer::Cursor::overrideController->setOverride(shape, Pointer::Cursor::CURSOR_OVERRIDE_UNKNOWN);
}
void CAetherBar::releaseCursor() {
    if (cursorOwner != this)
        return;
    cursorOwner = nullptr;
    if (Pointer::Cursor::overrideController)
        Pointer::Cursor::overrideController->unsetOverride(Pointer::Cursor::CURSOR_OVERRIDE_UNKNOWN);
}

void CAetherBar::setHovered(int i) {
    if (i == m_hovered)
        return;
    const int WAS = m_hovered;
    m_hovered     = i;
    if (!titleBar() && (WAS == BTN_NONE) != (i == BTN_NONE)) {
        if (i == BTN_NONE)
            releaseCursor();
        else // an arrow, not the text cursor of the app underneath
            takeCursor("left_ptr");
    }
    for (int k = 0; k < BTN_COUNT; ++k)
        *m_glow[k] = k == i ? 1.F : 0.F;
    // Lua decides what hovering the maximise button means
    if ((WAS == BTN_MAX) != (i == BTN_MAX) && validMapped(m_window)) {
        const auto B = buttonBox(BTN_MAX, boxGlobal().w).translate(boxGlobal().pos());
        (void)g_state->evHover->emit({PHLWINDOWREF{m_window}, i == BTN_MAX, sc<double>(B.x + B.w / 2), sc<double>(B.y + B.h)});
    }
}

// The pointer or the window can jump without a pointer movement
void CAetherBar::checkHover() {
    if (m_hovered != BTN_NONE && (!validMapped(m_window) || !m_window->m_workspace || !m_window->m_workspace->visible() || buttonAt(cursor()) != m_hovered))
        setHovered(BTN_NONE);
}

void CAetherBar::mouseMove(Event::SCallbackInfo& info) {
    if (!validMapped(m_window)) {
        m_dragPending = false;
        setHovered(BTN_NONE);
        return;
    }
    // Cheap geometry test first: only the bar (or the button cluster) under the pointer does a full hit test
    const auto P     = cursor();
    const double WIDE = boxGlobal().w;
    const bool OVER  = P.x >= (titleBar() ? 0 : WIDE - AREA_W) && P.y >= 0 && P.x < WIDE && P.y < rowHeight();
    // Dragging a window, or something inside an app such as a text selection
    const bool BUSY  = g_layoutManager->dragController()->target() != nullptr || (!m_took && g_pInputManager->hasHeldButtons());
    const bool SEEN  = m_window->m_workspace && m_window->m_workspace->visible();
    setHovered(OVER && !BUSY && SEEN && inputIsMine() ? buttonAt(P) : BTN_NONE);
    if (!titleBar() && !m_dragging && m_hovered == BTN_NONE) { // the pointer shows which way an edge goes
        using namespace Layout;
        const auto E = !BUSY && SEEN ? edgeAt(P) : CORNER_NONE;
        if (E != CORNER_NONE && reachable()) {
            m_edgeCursor = true;
            takeCursor(E == CORNER_LEFT || E == CORNER_RIGHT ? "ew-resize" : E == CORNER_TOP || E == CORNER_BOTTOM ? "ns-resize" : E == CORNER_TOPLEFT || E == CORNER_BOTTOMRIGHT ? "nwse-resize" : "nesw-resize");
        } else if (std::exchange(m_edgeCursor, false))
            releaseCursor();
    }

    if (m_dragPending && (g_pInputManager->getMouseCoordsInternal() - m_downAt).size() > 4) {
        m_dragPending = false;
        m_dragging    = true;
        g_layoutManager->beginDragTarget(m_window->layoutTarget(), MBIND_MOVE);
    }
}

// Fullscreen, or maximised: then there are no edges to pull
bool CAetherBar::fillsScreen() {
    const auto W = m_window.lock();
    const auto M = W ? W->m_monitor.lock() : nullptr;
    if (!M)
        return false;
    const auto WORK = M->logicalBoxMinusReserved();
    const auto SIZE = W->size(Desktop::View::IGeometric::GEOMETRIC_GOAL);
    return Fullscreen::controller()->isFullscreen(W) || (W->isFloating() && SIZE.x >= WORK.w - 8 && SIZE.y >= WORK.h - 8);
}

// Which edge or corner of a free window is at this point? A side moves alone, a corner moves two.
// Outside the window the usual grab area, inside a thin lip.
Layout::eRectCorner CAetherBar::edgeAt(const Vector2D& p) {
    using namespace Layout;
    static auto RESIZE = CConfigValue<Config::INTEGER>("general:resize_on_border");
    static auto EXTRA  = CConfigValue<Config::INTEGER>("general:extend_border_grab_area");
    static constexpr double LIP = 3, CORNER = 18;
    const auto   W    = m_window.lock();
    const auto   BOX  = boxGlobal();
    const double GRAB = W->presentation().borderSize() + *EXTRA, WIDE = BOX.w, HIGH = W->size(Desktop::View::IGeometric::GEOMETRIC_CURRENT).y;
    if (p.x < -GRAB || p.y < -GRAB || p.x >= WIDE + GRAB || p.y >= HIGH + GRAB)
        return CORNER_NONE;
    if (p.x >= LIP && p.y >= LIP && p.x < WIDE - LIP && p.y < HIGH - LIP) // well inside: the app's
        return CORNER_NONE;
    if (!*RESIZE || !W->isFloating() || fillsScreen() || (p.x >= 0 && p.y >= 0 && shown() && buttonAt(p) != BTN_NONE))
        return CORNER_NONE;
    // snapped against the side of the screen: the last pixels stay with the app, there is nothing to pull there
    const auto WORK = W->m_monitor->logicalBoxMinusReserved();
    if ((p.x >= 0 && p.x < LIP && BOX.x <= WORK.x + 2) || (p.x < WIDE && p.x >= WIDE - LIP && BOX.x + WIDE >= WORK.x + WORK.w - 2) || (p.y >= 0 && p.y < LIP && BOX.y <= WORK.y + 2) ||
        (p.y < HIGH && p.y >= HIGH - LIP && BOX.y + HIGH >= WORK.y + WORK.h - 2))
        return CORNER_NONE;
    int e = 0;
    e |= p.x < CORNER ? CORNER_LEFT : p.x >= WIDE - CORNER ? CORNER_RIGHT : 0;
    e |= p.y < CORNER ? CORNER_TOP : p.y >= HIGH - CORNER ? CORNER_BOTTOM : 0;
    return sc<eRectCorner>(e);
}

bool CAetherBar::startResize(const IPointer::SButtonEvent& e, const Vector2D& p) {
    const auto W = m_window.lock();
    const auto E = edgeAt(p);
    if (E == Layout::CORNER_NONE || !reachable())
        return false;
    Desktop::focusState()->fullWindowFocus(W, Desktop::FOCUS_REASON_CLICK);
    Desktop::windowState()->raise(W);
    m_took = m_dragging = true;
    m_button            = e.button;
    (void)g_state->evGrab->emit({PHLWINDOWREF{W}, std::string{"resize"}}); // snapped neighbours follow
    g_layoutManager->beginDragTarget(W->layoutTarget(), MBIND_RESIZE, E);
    return true;
}

// The strip was only clicked: the app gets the click after all
void CAetherBar::replayClick() {
    if (!validMapped(m_window) || !inputIsMine())
        return;
    const auto MS = sc<uint32_t>(std::chrono::duration_cast<std::chrono::milliseconds>(Time::steadyNow().time_since_epoch()).count());
    g_pSeatManager->sendPointerButton(MS, BTN_LEFT, WL_POINTER_BUTTON_STATE_PRESSED);
    g_pSeatManager->sendPointerFrame();
    g_pSeatManager->sendPointerButton(MS + 1, BTN_LEFT, WL_POINTER_BUTTON_STATE_RELEASED);
    g_pSeatManager->sendPointerFrame();
}

// The app's own title bar was double-clicked. Requests that follow no click (at start-up) stay ignored.
void CAetherBar::maximizeAsked() {
    if (validMapped(m_window) && !titleBar() && Time::steadyNow() - m_lastPress < std::chrono::milliseconds(700))
        g_pEventLoopManager->doLater([W = m_window] {
            if (g_state && validMapped(W))
                (void)g_state->evButton->emit({PHLWINDOWREF{W}, std::string{"maximize"}});
        });
}

// Hyprland's own resize band sits under the bar, so the edge above it is handled here
bool CAetherBar::startTopEdgeResize(Event::SCallbackInfo& info, const Vector2D& p) {
    static auto RESIZE = CConfigValue<Config::INTEGER>("general:resize_on_border");
    static auto EXTRA  = CConfigValue<Config::INTEGER>("general:extend_border_grab_area");
    const auto  W      = m_window.lock();
    if (!titleBar() || !*RESIZE || Fullscreen::controller()->isFullscreen(W))
        return false;
    const double GRAB = W->presentation().borderSize() + *EXTRA;
    // inside: a 3px lip of the bar itself; outside: the usual grab area
    if (p.y >= 3 || p.y < -GRAB || p.x < -GRAB || p.x >= m_assigned.w + GRAB || (p.y >= 0 && buttonAt(p) != BTN_NONE))
        return false;
    Desktop::focusState()->fullWindowFocus(W, Desktop::FOCUS_REASON_CLICK);
    if (W->isFloating())
        Desktop::windowState()->raise(W);
    g_layoutManager->beginDragTarget(W->layoutTarget(), MBIND_RESIZE);
    info.cancelled = true;
    m_took = m_dragging = true;
    return true;
}

void CAetherBar::mouseButton(Event::SCallbackInfo& info, const IPointer::SButtonEvent& e) {
    if (e.state != WL_POINTER_BUTTON_STATE_PRESSED) {
        if (!m_took || e.button != m_button)
            return;
        // The press was taken, so the release is too, wherever the window is by now
        info.cancelled = true;
        m_took = m_dragPending = false;
        const int PRESSED = std::exchange(m_pressed, sc<int>(BTN_NONE));
        const bool STRIP  = std::exchange(m_strip, false);
        if (std::exchange(m_dragging, false)) {
            g_layoutManager->endDragTarget();
            return;
        }
        if (STRIP) {
            replayClick();
            return;
        }
        damageEntire();
        if (PRESSED != BTN_NONE && validMapped(m_window) && inputIsMine() && buttonAt(cursor()) == PRESSED) {
            setHovered(BTN_NONE); // the window is about to go somewhere else
            static constexpr const char* NAMES[] = {"close", "maximize", "minimize"};
            (void)g_state->evButton->emit({PHLWINDOWREF{m_window}, std::string{NAMES[PRESSED]}});
        }
        return;
    }

    if (!validMapped(m_window) || !m_window->m_workspace || !m_window->m_workspace->visible() || (sc<uint32_t>(g_pInputManager->getModsFromAllKBs()) & (1 | 4 | 8 | 64)) != 0) // shift, ctrl, alt, super; not caps or num lock
       
        return; // with a modifier held the user's own mouse shortcuts apply
    const auto P     = cursor();
    const bool TITLE = titleBar();
    const double H   = rowHeight(), WIDE = boxGlobal().w;
    if (!TITLE && e.button == BTN_LEFT && !m_took) {
        if (P.x >= 0 && P.y >= 0 && P.x < WIDE && P.y < 60)
            m_lastPress = Time::steadyNow();
        if (startResize(e, P)) {
            info.cancelled = true;
            return;
        }
    }
    // In transparent mode the buttons are ours, and for windows without a title bar of their own the strip
    // beside them: dragging it moves the window, a plain click is passed on to the app.
    const bool STRIP   = !TITLE && m_drag != DRAG_NONE && e.button == BTN_LEFT && P.x >= 0 && P.x < WIDE - AREA_W && P.y >= 0 && P.y < g_state->config.height->value();
    const bool IN_AREA = TITLE ? (P.x >= -20 && P.y >= -20 && P.x <= WIDE + 20 && P.y <= H)
                               : STRIP || (P.x >= WIDE - AREA_W && P.y >= 0 && P.x < WIDE && P.y < H);
    if (!IN_AREA || !inputIsMine())
        return;

    const auto W = m_window.lock();
    if (e.button == BTN_LEFT && startTopEdgeResize(info, P))
        return;
    if (TITLE && (P.x < 0 || P.y < 0 || P.x >= WIDE || P.y >= H))
        return;
    if (W->hasPopupAt(P + boxGlobal().pos())) // a menu hanging over the bar keeps its clicks
        return;

    const int OVER = buttonAt(P);
    if (!TITLE && OVER == BTN_NONE && !STRIP)
        return;

    info.cancelled = true;
    if (m_took) // a second mouse button while the first is still down
        return;
    m_took    = true;
    m_button  = e.button;
    m_pressed = e.button == BTN_LEFT ? OVER : BTN_NONE; // only the left button presses
    if (Desktop::focusState()->window() != W)
        Desktop::focusState()->fullWindowFocus(W, Desktop::FOCUS_REASON_CLICK);
    if (W->isFloating())
        Desktop::windowState()->raise(W);
    if (e.button != BTN_LEFT)
        return;

    if (m_pressed != BTN_NONE) {
        damageEntire();
        return;
    }
    m_strip        = STRIP;
    const auto NOW = Time::steadyNow();
    if ((TITLE || m_drag == DRAG_FULL) && std::chrono::duration_cast<std::chrono::milliseconds>(NOW - m_lastDown).count() < 400 && (g_pInputManager->getMouseCoordsInternal() - m_downAt).size() < 6) {
        m_lastDown = {};
        m_strip    = false;
        (void)g_state->evButton->emit({PHLWINDOWREF{W}, std::string{"maximize"}});
        return;
    }
    m_lastDown    = NOW;
    m_downAt      = g_pInputManager->getMouseCoordsInternal();
    m_dragPending = true;
}

// ---- drawing

void CAetherBar::draw(Render::CRenderContext& ctx, PHLMONITOR, const float& a, const Render::SWindowRenderPresentation&) {
    if (!validMapped(m_window) || !shown() || !m_window->m_ruleApplicator->decorate().valueOrDefault())
        return;
    const int EXTENT = titleBar() ? g_state->config.height->value() : 0;
    if (EXTENT != m_lastExtent) {
        m_lastExtent = EXTENT;
        g_pDecorationPositioner->repositionDeco(this);
    }
    Render::IHyprRenderer::addPassElement(ctx, makeUnique<CAetherBarPass>(this, a));
}

void CAetherBar::drawTitle(Render::CRenderContext& ctx, const CBox& bar, float scale, float a) {
    const bool  FOCUSED = m_window.lock() == Desktop::focusState()->window();
    const auto  COLOR   = color(FOCUSED ? g_state->config.text : g_state->config.textInactive);
    const auto  TEXT    = m_window->metadata().title();
    const int   SIZE    = std::round(g_state->config.textSize->value() * scale);
    const float SIDE    = (BTN_COUNT * BTN_W + BTN_PAD * 3) * scale;
    const int   MAXW    = bar.w - 2 * SIDE;
    if (MAXW < 40 * scale || TEXT.empty())
        return;
    if (!m_title || m_title->m_texID == 0 || TEXT != m_titleText || COLOR != m_titleColor || SIZE != m_titleSize || m_resized) {
        m_title     = g_pHyprRenderer->renderText(TEXT, COLOR, SIZE, false, g_state->config.font->value(), MAXW, 500);
        m_titleText = TEXT, m_titleColor = COLOR, m_titleSize = SIZE, m_resized = false;
    }
    if (!m_title)
        return;
    CBox box = {bar.x + (bar.w - m_title->m_size.x) / 2, bar.y + (g_state->config.height->value() * scale - m_title->m_size.y) / 2, m_title->m_size.x, m_title->m_size.y};
    g_pHyprOpenGL->renderTexture(ctx, m_title, box.round(), {.a = a});
}

void CAetherBar::renderPass(Render::CRenderContext& ctx, PHLMONITOR mon, float a) {
    const auto W = m_window.lock();
    if (!W || !mon)
        return;
    static auto  BLUR    = CConfigValue<Config::BOOL>("decoration:blur:enabled");
    const bool   TITLE   = titleBar();
    const bool   FOCUSED = W == Desktop::focusState()->window();
    const float  SCALE   = mon->m_scale;
    const double H       = rowHeight();
    const auto   DECO    = boxGlobal();
    const double ROUND   = W->presentation().rounding();
    Vector2D     POS;

    // Window's own rounded box, reused for clipping the overlay to the window's corners
    CBox win;
    if (ROUND > 0) {
        win = {W->position(Desktop::View::IGeometric::GEOMETRIC_CURRENT) + W->presentation().floatingOffset() - mon->m_position + Vector2D{1, 1},
               W->size(Desktop::View::IGeometric::GEOMETRIC_CURRENT) - Vector2D{2, 2}};
        win.translate(W->m_workspace && !(W->m_state & Desktop::View::WINDOW_STATE_PINNED) ? W->m_workspace->m_renderOffset->value() : Vector2D()).scale(SCALE).round();
    }
    const auto SET_STENCIL = [&](GLenum func) {
        if (win.w < 1 || win.h < 1)
            return;
        // Whatever was drawn before may have left writing off. Then the mask stays empty and hides everything.
        glStencilMask(-1);
        glClearStencil(0);
        glClear(GL_STENCIL_BUFFER_BIT);
        g_pHyprOpenGL->setCapStatus(GL_STENCIL_TEST, true);
        glStencilFunc(GL_ALWAYS, 1, -1);
        glStencilOp(GL_KEEP, GL_KEEP, GL_REPLACE);
        glColorMask(GL_FALSE, GL_FALSE, GL_FALSE, GL_FALSE);
        g_pHyprOpenGL->renderRect(ctx, win, CHyprColor(0, 0, 0, 0), {.round = sc<int>(std::round(ROUND * SCALE)), .roundingPower = W->presentation().roundingPower()});
        glColorMask(GL_TRUE, GL_TRUE, GL_TRUE, GL_TRUE);
        glStencilFunc(func, 1, -1);
        glStencilOp(GL_KEEP, GL_KEEP, GL_KEEP);
    };
    const auto RESET_STENCIL = [&] {
        glClearStencil(0);
        glClear(GL_STENCIL_BUFFER_BIT);
        g_pHyprOpenGL->setCapStatus(GL_STENCIL_TEST, false);
        glStencilMask(-1);
        glStencilFunc(GL_ALWAYS, 1, 0xFF);
    };

    if (TITLE) {
        // Classic bar: kept for plugin:aetherbars:title = true
        auto bg = color(FOCUSED ? g_state->config.bar : g_state->config.barInactive);
        bg.a *= a;

        // Taller than the bar so that only its top corners round; the rest is masked out below
        CBox box = {DECO.x - mon->m_position.x, DECO.y - mon->m_position.y, DECO.w, H + ROUND * 3};
        box.translate(W->presentation().floatingOffset()).scale(SCALE).round();
        if (box.w < 1 || box.h < 1)
            return;
        POS = box.pos();
        CBox clip = {box.x, box.y, box.w, std::round(H * SCALE)};
        if (ROUND > 0) // meet the window's rounded top corners
            clip.h += std::round(W->presentation().rounding() * SCALE);
        g_pHyprOpenGL->scissor(ctx, clip);

        if (ROUND > 0) // stencil out the window itself
            SET_STENCIL(GL_NOTEQUAL);
        const int R = std::max(0.0, std::round(ROUND * SCALE) - (ROUND > 0 ? 1 : 0));
        if (g_state->config.blur->value() && *BLUR && bg.a < 1.F)
            g_pHyprOpenGL->renderRect(ctx, box, bg, {.round = R, .roundingPower = W->presentation().roundingPower(), .blur = true, .blurA = a});
        else
            g_pHyprOpenGL->renderRect(ctx, box, bg, {.round = R, .roundingPower = W->presentation().roundingPower()});
        if (ROUND > 0)
            RESET_STENCIL();

        drawTitle(ctx, box, SCALE, a);
    } else {
        // Borderless look: no bar, no title. Just a translucent pill behind the buttons,
        // floating inside the window's top-right corner over the app's own content.
        CBox base = {DECO.x - mon->m_position.x, DECO.y - mon->m_position.y, DECO.w, H};
        base.translate(W->presentation().floatingOffset()).scale(SCALE).round();
        if (base.w < AREA_W * SCALE || base.h < 1)
            return;
        POS = base.pos();

        if (ROUND > 0) // keep the pill and buttons inside the window's rounded corners
            SET_STENCIL(GL_EQUAL);
        CBox clip = {base.x + (DECO.w - AREA_W - 4) * SCALE, base.y, (AREA_W + 4) * SCALE, std::round(H * SCALE)};
        g_pHyprOpenGL->scissor(ctx, clip);

        const double PAD  = 3;
        CBox         pill = {base.x + (DECO.w - AREA_W) * SCALE, base.y + (PAD + m_top) * SCALE, (AREA_W - 3) * SCALE, (H - m_top - 2 * PAD) * SCALE};
        pill.round();
        look(ctx, pill, mon);
        if (m_cover && m_backKnown) {
            auto back = m_back;
            back.a    = a;
            g_pHyprOpenGL->renderRect(ctx, CBox{base.x + (DECO.w - AREA_W) * SCALE, base.y, AREA_W * SCALE, H * SCALE}.round(), back, {});
        }
        // Clear, unless the icons could not be made out against the app
        auto bg = mix(color(g_state->config.bar), CHyprColor{0.95F, 0.95F, 0.96F, 1.F}, m_dark->value());
        bg.a    = a * m_veil->value() * std::min(1.F, 0.78F + 0.22F * sc<float>(g_state->config.glass->value()));
        if (bg.a > 0.002F && pill.w >= 1 && pill.h >= 1)
            g_pHyprOpenGL->renderRect(ctx, pill, bg, {.round = sc<int>(std::round(8 * SCALE)), .roundingPower = 2.4F});
    }

    auto TEXT = color(FOCUSED ? g_state->config.text : g_state->config.textInactive);
    auto INK  = CHyprColor{0.086F, 0.086F, 0.1F, 1.F}; // on light apps
    if (!TITLE) {
        TEXT   = CHyprColor{0.957F, 0.957F, 0.96F, FOCUSED ? 1.F : 0.62F};
        INK.a  = FOCUSED ? 1.F : 0.62F;
    }
    // Maximised: Hyprland's own way, or a floating window that fills the work area (aether-snap.lua)
    const auto   WORK  = mon->logicalBoxMinusReserved();
    const auto   SIZE  = W->size(Desktop::View::IGeometric::GEOMETRIC_CURRENT);
    const bool   MAXED = Fullscreen::controller()->isFullscreen(W, Fullscreen::FSMODE_MAXIMIZED) || (W->isFloating() && SIZE.x >= WORK.w - 8 && SIZE.y >= WORK.h - 8);
    const float ON_LIGHT = TITLE ? 0.F : m_dark->value();
    for (int i = 0; i < BTN_COUNT; ++i) {
        CBox b = buttonBox(i, DECO.w);
        if (b.x < 0)
            break; // too narrow for all three: close stays longest
        b.scale(SCALE).translate(POS).round();
        const float GLOW = m_glow[i]->value();
        if (GLOW > 0.004F) {
            auto light = color(i == BTN_CLOSE ? g_state->config.closeHover : g_state->config.hover);
            if (!TITLE && i != BTN_CLOSE)
                light = mix(light, CHyprColor{0.F, 0.F, 0.F, light.a}, m_dark->value());
            light.a *= a * GLOW * (m_pressed == i ? 0.65F : TITLE ? 1.F : 1.4F);
            g_pHyprOpenGL->renderRect(ctx, b, light, {.round = sc<int>(std::round(8 * SCALE)), .roundingPower = 2.4F});
        }
        // two fixed tones per icon, cross-faded, so the cache stays small
        const auto DRAW = [&](const CHyprColor& c, float alpha) {
            if (alpha < 0.01F)
                return;
            const auto T = glyph(i == BTN_CLOSE ? G_CLOSE : i == BTN_MIN ? G_MIN : MAXED ? G_RESTORE : G_MAX, SCALE, c);
            if (!T)
                return;
            CBox at = {b.x + (b.w - T->m_size.x) / 2, b.y + (b.h - T->m_size.y) / 2, T->m_size.x, T->m_size.y};
            g_pHyprOpenGL->renderTexture(ctx, T, at.round(), {.a = a * alpha});
        };
        const float REST = i == BTN_CLOSE ? 1.F - GLOW : 1.F;
        DRAW(TEXT, REST * (1.F - ON_LIGHT));
        DRAW(INK, REST * ON_LIGHT);
        if (i == BTN_CLOSE)
            DRAW(CHyprColor{1.F, 1.F, 1.F, 1.F}, GLOW);
    }
    g_pHyprOpenGL->scissor(ctx, nullptr);
    if (!TITLE && ROUND > 0)
        RESET_STENCIL();
}

std::vector<UP<IPassElement>> CAetherBarPass::draw(Render::CRenderContext& ctx) {
    m_bar->renderPass(ctx, ctx.m_data.pMonitor.lock(), m_a);
    return {};
}

bool CAetherBarPass::needsLiveBlur(Render::CRenderContext&) {
    static auto BLUR = CConfigValue<Config::BOOL>("decoration:blur:enabled");
    return *BLUR && g_state->config.blur->value() && g_state->config.title->value();
}

std::optional<CBox> CAetherBarPass::boundingBox(Render::CRenderContext& ctx) {
    return m_bar->areaGlobal().translate(-ctx.m_data.pMonitor->m_position).expand(m_bar->titleBar() ? 20 : 4);
}
