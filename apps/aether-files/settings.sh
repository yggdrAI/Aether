# settings.sh: Dolphin's own settings, through KDE's own tool. HOME decides whose.
w() { kwriteconfig6 --file "$1" --group "$2" --key "$3" ${5:+--type $5} "$4"; }
d() { w dolphinrc "$@"; }
d General RememberOpenedTabs true bool; d General GlobalViewProps true bool; d General ShowStatusBar FullWidth; d General ShowZoomSlider true bool; d General ShowFullPath false bool; d General RenameInline true bool; d General ConfirmClosingMultipleTabs false bool; d General UseTabForSwitchingSplitView true bool; d General AutoExpandFolders true bool; d General BrowseThroughArchives true bool; d General EnlargeSmallPreviews false bool; d General HideXTrashFile true bool; d General ShowPasteBarAfterCopying false bool; d General EditableUrl false bool
d IconsMode IconSize 64; d IconsMode PreviewSize 96; d IconsMode MaximumTextLines 2; d DetailsMode IconSize 24; d DetailsMode PreviewSize 24; d CompactMode IconSize 24; d CompactMode PreviewSize 24; d PlacesPanel IconSize 22
d ContextMenu ShowOpenInSplitView true bool; d ContextMenu ShowOpenInNewTab true bool; d ContextMenu ShowOpenInNewWindow true bool; d ContextMenu ShowCopyMoveMenu true bool; d ContextMenu ShowDuplicateHere true bool; d ContextMenu ShowCopyLocation true bool; d ContextMenu ShowOpenTerminal true bool; d ContextMenu ShowAddToPlaces true bool; d ContextMenu ShowSortBy false bool; d ContextMenu ShowViewMode false bool; d ContextMenu ShowCopyToOtherSplitView true bool; d ContextMenu ShowMoveToOtherSplitView true bool
d VersionControl enabledPlugins Git
d PreviewSettings Plugins appimagethumbnail,audiothumbnail,blenderthumbnail,comicbookthumbnail,cursorthumbnail,djvuthumbnail,ebookthumbnail,exrthumbnail,ffmpegthumbs,gsthumbnail,imagethumbnail,jpegthumbnail,kraorathumbnail,windowsexethumbnail,windowsimagethumbnail,mobithumbnail,opendocumentthumbnail,rawthumbnail,svgthumbnail
d PreviewSettings MaximumRemoteSize 0
kwriteconfig6 --file dolphinrc --group UiSettings --key ColorScheme --delete ""; kwriteconfig6 --file dolphinrc --group KDE --key widgetStyle --delete ""
w kdeglobals KDE widgetStyle aether; w kdeglobals Icons Theme aether-glass; w kdeglobals KDE SingleClick false bool; w kdeglobals General TerminalApplication kitty; w kdeglobals General TerminalService kitty.desktop
# menu entries nobody asked for stay out
for x in kactivitymanagerd_fileitem_linking_plugin forgetfileitemaction runInKonsole; do w kservicemenurc Show $x false bool; done
# Index: names, dates and tags only, never contents; not the noisy folders
cat > "$HOME/.config/baloofilerc" <<'B'
[Basic Settings]
Indexing-Enabled=true

[General]
exclude folders[$e]=$HOME/Projects/,$HOME/.cache/
folders[$e]=$HOME/
index hidden folders=false
only basic indexing=true
B
mkdir -p "$HOME/.local/share/dolphin/view_properties/global"; v="$HOME/.local/share/dolphin/view_properties/global/.directory"
[ -s "$v" ] || printf '[Dolphin]\nPreviewsShown=true\nTimestamp=%s\nVersion=4\nViewMode=0\nVisibleRoles=CustomizedDetails,Details_text,Details_size,Details_modificationtime,Details_type\n' "$(date +%-Y,%-m,%-d,%-H,%-M,%-S)" > "$v"
