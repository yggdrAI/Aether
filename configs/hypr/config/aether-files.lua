-- Lets Qt find the "aether" style that gives Dolphin its glass (~/.local/share/aether-files)
hl.env("QT_PLUGIN_PATH", os.getenv("HOME") .. "/.local/lib/qt6/plugins")
