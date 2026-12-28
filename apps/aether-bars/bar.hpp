#pragma once
#define WLR_USE_UNSTABLE
#include <hyprland/src/layout/LayoutManager.hpp>
#include <hyprland/src/render/decorations/IHyprWindowDecoration.hpp>
#include <hyprland/src/render/OpenGL.hpp>
#include <hyprland/src/render/pass/PassElement.hpp>
#include <hyprland/src/devices/IPointer.hpp>
#include <hyprland/src/helpers/AnimatedVariable.hpp>
#include <hyprland/src/helpers/time/Time.hpp>
#include <hyprland/src/helpers/signal/Signal.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopTimer.hpp>
#include <array>
#include "globals.hpp"

class CAetherBar : public IHyprWindowDecoration {
  public:
    CAetherBar(PHLWINDOW);
    virtual ~CAetherBar();

    virtual SDecorationPositioningInfo getPositioningInfo();
    virtual void                       onPositioningReply(const SDecorationPositioningReply& reply);
    virtual void                       draw(Render::CRenderContext& ctx, PHLMONITOR monitor, const float& a, const Render::SWindowRenderPresentation& presentation);
    virtual eDecorationType            getDecorationType() { return DECORATION_CUSTOM; }
    virtual void                       updateWindow(PHLWINDOW) { damageEntire(); }
    virtual void                       damageEntire();
    virtual eDecorationLayer           getDecorationLayer() override { return titleBar() ? DECORATION_LAYER_UNDER : DECORATION_LAYER_OVER; }
    virtual uint64_t                   getDecorationFlags() override {
        return DECORATION_ALLOWS_MOUSE_INPUT | DECORATION_PART_OF_MAIN_WINDOW | (titleBar() ? 0 : DECORATION_NON_SOLID);
    }
    virtual std::string                getDisplayName() override { return "AetherBar"; }

    PHLWINDOW                          owner() { return m_window.lock(); }
    void                               updateRules();
    void                               refresh();
    void                               checkHover();
    void                               renderPass(Render::CRenderContext& ctx, PHLMONITOR, float a);
    CBox                               boxGlobal();
    CBox                               areaGlobal();
    bool                               shown();
    bool                               titleBar();

    WP<CAetherBar>                       m_self;

  private:
    PHLWINDOWREF                          m_window;
    CBox                                  m_assigned;
    bool                                  m_hidden = false, m_resized = false;
    int                                   m_lastExtent = -1;
    int                                   m_top = 0; // room above the buttons, to line up with taller toolbars
    bool                                  m_cover = false, m_backKnown = false; // paint over the app's own buttons
    CHyprColor                            m_back; // in the colour around them
    double                                rowHeight();

    SP<Render::ITexture>                  m_title;
    std::string                           m_titleText;
    CHyprColor                            m_titleColor;
    int                                   m_titleSize = 0;

    std::array<PHLANIMVAR<float>, BTN_COUNT> m_glow;   // 0..1 hover light per button
    PHLANIMVAR<float>                     m_dark, m_veil;   // 0..1: dark icons, backing behind them
    SP<CEventLoopTimer>                   m_timer;
    Time::steady_tp                       m_lookedAt;
    GLuint                                m_pbo      = 0;
    int                                   m_fetching = 0; // pixels on their way from the graphics card
    uint32_t                              m_button   = 0;
    int                                   m_hovered = BTN_NONE, m_pressed = BTN_NONE;
    bool                                  m_took = false, m_dragPending = false, m_dragging = false, m_doubleClicked = false;
    bool                                  m_strip = false;   // the press was on the free part of the top strip
    bool                                  m_edgeCursor = false;
    enum eDrag { DRAG_NONE, DRAG_MOVE, DRAG_FULL } m_drag = DRAG_FULL; // aetherbars:drag = 0 | move | (nothing)
    Vector2D                              m_downAt;
    Time::steady_tp                       m_lastDown;

    CHyprSignalListener                   m_onButton, m_onMove, m_onState;
    Time::steady_tp                       m_lastPress; // any left press on this window

    Vector2D                              cursor();
    bool                                  inputIsMine();
    int                                   buttonAt(const Vector2D& local);
    CBox                                  buttonBox(int i, double width);
    void                                  setHovered(int i);
    void                                  mouseButton(Event::SCallbackInfo& info, const IPointer::SButtonEvent& e);
    void                                  mouseMove(Event::SCallbackInfo& info);
    void                                  takeCursor(const std::string& shape);
    void                                  releaseCursor();
    bool                                  reachable();
    bool                                  fillsScreen();
    Layout::eRectCorner                   edgeAt(const Vector2D& local);
    bool                                  startResize(const IPointer::SButtonEvent& e, const Vector2D& local);
    void                                  replayClick();
    void                                  maximizeAsked();
    void                                  look(Render::CRenderContext& ctx, const CBox& area, PHLMONITOR mon);
    void                                  onTimer();
    bool                                  startTopEdgeResize(Event::SCallbackInfo& info, const Vector2D& local);
    void                                  drawTitle(Render::CRenderContext& ctx, const CBox& bar, float scale, float a);
};

class CAetherBarPass : public IPassElement {
  public:
    CAetherBarPass(CAetherBar* bar, float a) : m_bar(bar), m_a(a) {}
    virtual std::vector<UP<IPassElement>> draw(Render::CRenderContext& ctx) override;
    virtual bool                          needsLiveBlur(Render::CRenderContext&) override;
    virtual bool                          needsPrecomputeBlur(Render::CRenderContext&) override { return false; }
    virtual std::optional<CBox>           boundingBox(Render::CRenderContext& ctx) override;
    virtual const char*                   passName() override { return "CAetherBarPass"; }
    virtual ePassElementType              type() override { return EK_CUSTOM; }

  private:
    CAetherBar* m_bar;
    float     m_a;
};
