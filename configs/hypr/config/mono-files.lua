-- Lets Qt find the "mono" style that gives Dolphin its glass (~/.local/share/mono-files)
hl.env("QT_PLUGIN_PATH", os.getenv("HOME") .. "/.local/lib/qt6/plugins")
