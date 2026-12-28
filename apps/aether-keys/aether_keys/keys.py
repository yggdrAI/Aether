"""Key combinations: one spelling for all sources, so they can be compared.
A combination is "super+shift+s"; the key is what the current layout types without modifiers."""
import ctypes, ctypes.util, functools, json, re
from .common import run

MODS = ["super", "ctrl", "alt", "shift"]
ALIAS = {"super": "super", "win": "super", "logo": "super", "meta": "super", "mod4": "super", "cmd": "super", "super_l": None, "control": "ctrl", "ctrl": "ctrl", "ctl": "ctrl", "primary": "ctrl",
         "alt": "alt", "mod1": "alt", "opt": "alt", "option": "alt", "shift": "shift"}
SPELL = {"enter": "return", "esc": "escape", "del": "delete", "ins": "insert", "pgup": "prior", "pageup": "prior", "page_up": "prior", "pgdn": "next", "pagedown": "next", "page_down": "next",
         "arrowleft": "left", "arrowright": "right", "arrowup": "up", "arrowdown": "down", "leftarrow": "left", "rightarrow": "right", "uparrow": "up", "downarrow": "down", "spacebar": "space", "printscreen": "print", "prtsc": "print",
         "/": "slash", ".": "period", ",": "comma", ";": "semicolon", "'": "apostrophe", "`": "grave", "[": "bracketleft", "]": "bracketright", "\\": "backslash", "-": "minus", "=": "equal", "+": "plus", "quote": "apostrophe",
         "backquote": "grave", "break": "pause", "kp_enter": "kp_enter", "lmb": "mouse:272", "rmb": "mouse:273", "mmb": "mouse:274", "menu": "menu", "contextmenu": "menu", "dot": "period"}
LABEL = {"return": "Enter", "escape": "Esc", "prior": "PgUp", "next": "PgDn", "slash": "/", "period": ".", "comma": ",", "semicolon": ";", "apostrophe": "'", "grave": "`", "bracketleft": "[", "bracketright": "]", "backslash": "\\",
         "minus": "−", "equal": "=", "plus": "+", "left": "←", "right": "→", "up": "↑", "down": "↓", "space": "Space", "print": "Print", "backspace": "Backspace", "delete": "Del", "insert": "Ins", "tab": "Tab",
         "mouse:272": "Left button", "mouse:273": "Right button", "mouse:274": "Middle button", "mouse:275": "Back button", "mouse:276": "Forward button", "mouse_up": "Scroll up", "mouse_down": "Scroll down",
         "mouse_left": "Scroll left", "mouse_right": "Scroll right", "kp_subtract": "Num −", "kp_add": "Num +", "kp_multiply": "Num ×", "kp_divide": "Num ÷", "kp_enter": "Num Enter", "caps_lock": "Caps Lock",
         "xf86audioraisevolume": "Volume up", "xf86audiolowervolume": "Volume down", "xf86audiomute": "Mute", "xf86audiomicmute": "Mic mute", "xf86audioplay": "Play", "xf86audiopause": "Pause", "xf86audionext": "Next track",
         "xf86audioprev": "Previous track", "xf86audiostop": "Stop", "xf86monbrightnessup": "Brightness up", "xf86monbrightnessdown": "Brightness down", "xf86calculator": "Calculator", "xf86poweroff": "Power",
         "xf86sleep": "Sleep", "xf86tools": "Tools", "xf86homepage": "Home page", "xf86mail": "Mail", "xf86search": "Search", "xf86back": "Browser back", "xf86forward": "Browser forward", "xf86explorer": "Files key",
         "xf86touchpadtoggle": "Touchpad", "xf86rfkill": "Flight mode", "xf86launch1": "Launch 1", "xf86kbdbrightnessup": "Key light up", "xf86kbdbrightnessdown": "Key light down"}
MODNAME = {"super": "Super", "ctrl": "Ctrl", "alt": "Alt", "shift": "Shift"}


class _Names(ctypes.Structure):
    _fields_ = [(n, ctypes.c_char_p) for n in ("rules", "model", "layout", "variant", "options")]


@functools.cache
def board():
    """The keyboard layout Hyprland uses: which key types what, without modifiers."""
    x = ctypes.CDLL(ctypes.util.find_library("xkbcommon") or "libxkbcommon.so.0")
    for f in ("xkb_context_new", "xkb_keymap_new_from_names"): getattr(x, f).restype = ctypes.c_void_p
    get = lambda o: (json.loads(run("hyprctl", "-j", "getoption", "input:" + o, timeout=3)[1] or "{}").get("str") or "").replace("[[EMPTY]]", "").encode() or None
    try: names = _Names(None, get("kb_model"), get("kb_layout") or b"us", get("kb_variant"), get("kb_options"))
    except ValueError: names = _Names(None, None, b"us", None, None)
    ctx = ctypes.c_void_p(x.xkb_context_new(0))
    km = ctypes.c_void_p(x.xkb_keymap_new_from_names(ctx, ctypes.byref(names), 0) or x.xkb_keymap_new_from_names(ctx, ctypes.byref(_Names(None, None, b"us", None, None)), 0))
    x.xkb_keymap_key_get_syms_by_level.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_uint32, ctypes.c_uint32, ctypes.POINTER(ctypes.POINTER(ctypes.c_uint32))]
    codes, first, name = {}, {}, ctypes.create_string_buffer(64)
    for code in range(9, 256):
        syms = ctypes.POINTER(ctypes.c_uint32)()
        if x.xkb_keymap_key_get_syms_by_level(km, code, 0, 0, ctypes.byref(syms)) > 0:
            x.xkb_keysym_get_name(syms[0], name, 64)
            n = name.value.decode(); codes[code] = n; first.setdefault(n.lower(), code)
    return x, codes, first


@functools.cache
def spelled(key):
    """The key's official name ("Return", "XF86AudioPlay"), or None if there is no such key."""
    x, codes, first = board()
    if key in first: return codes[first[key]]
    for flag in (0, 1):
        sym = x.xkb_keysym_from_name(key.encode(), flag)
        if sym:
            name = ctypes.create_string_buffer(64); x.xkb_keysym_get_name(sym, name, 64); return name.value.decode()


def join(mods, key): return "+".join([m for m in MODS if m in mods] + [key])


def parse(text):
    """Any usual spelling ("SUPER + SHIFT + code:12", "ctrl+/") to the one used here. None if it is not a combination."""
    t = str(text).strip()
    if not t: return None
    plus = re.search(r"[^\s+]\s*\+\s*\+$", t)
    if plus: t = t[:-1].rstrip(" +") + " + plus"
    parts = [p.strip() for p in re.split(r"\s*\+\s*(?=[^+])|\s+(?=\S)(?!\+)", t) if p.strip()] if t not in "+-" else [t]
    mods, key = set(), None
    for i, p in enumerate(parts):
        low = p.lower()
        if low in ALIAS and ALIAS[low] and i < len(parts) - 1: mods.add(ALIAS[low]); continue
        if key is not None or i < len(parts) - 1 and low not in ALIAS: return None
        key = low
    if key is None: return None
    key = SPELL.get(key, key)
    if key.startswith("code:"):
        try: key = board()[1].get(int(key[5:]), key).lower()
        except ValueError: return None
    elif not key.startswith("mouse"):
        name = spelled(key)
        if not name: return None
        key = name.lower()
    elif not re.fullmatch(r"mouse(:\d+|_(up|down|left|right))", key): return None
    return join(mods, key)


def from_mask(mask, key, code):
    mods = {n for n, b in (("super", 64), ("ctrl", 4), ("alt", 8), ("shift", 1)) if (mask or 0) & b}
    if code: key = board()[1].get(code, f"code:{code}")
    return join(mods, SPELL.get(str(key).lower(), str(key).lower()))


def split(combo):
    if combo.endswith("++"): return combo[:-2].split("+"), "+"
    *mods, key = combo.split("+")
    return mods, key


def hypr(combo):
    """For hl.bind. The number row goes by key position, as in binds.lua, so it works on every layout."""
    mods, key = split(combo)
    first = board()[2]
    if re.fullmatch(r"\d", key) and key in first: key = f"code:{first[key]}"
    elif not key.startswith(("mouse", "code:")): key = spelled(key) or key
    return " + ".join([{"super": "SUPER", "ctrl": "CTRL", "alt": "ALT", "shift": "SHIFT"}[m] for m in mods] + [key])


def label(key): return LABEL.get(key) or (key.upper() if len(key) == 1 or re.fullmatch(r"f\d+", key) else key.replace("xf86", "").replace("kp_", "Num ").replace("_", " ").capitalize())
def caps(combo): m, k = split(combo); return [MODNAME[x] for x in m] + [label(k)]
def say(combo): return " + ".join(caps(combo))


def pressable(combo):
    """False when no key of this layout types that symbol by itself: Hyprland then never sees it."""
    key = split(combo)[1]
    return key.startswith("mouse") or key in board()[2]


def layout():
    """For the window: key number -> name used here."""
    return {str(c): n.lower() for c, n in board()[1].items()}
