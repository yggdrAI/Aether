# Dolphin's navigation tree. Rebuild only if it stops loading after a big KDE update: make -C ~/.local/share/aether-files/nav install
DEST ?= $(HOME)/.local/lib/qt6/plugins/aether
KF = /usr/include/KF6
FLAGS = -O2 -Wall -fPIC -shared -std=c++20 -fvisibility=hidden $(shell pkg-config --cflags Qt6Widgets Qt6Xml Qt6DBus) -I$(KF)/KIOFileWidgets -I$(KF)/KIOCore -I$(KF)/KIOGui -I$(KF)/KIO -I$(KF)/KBookmarks -I$(KF)/KCoreAddons -I$(KF)/KConfigCore -I$(KF)/KConfig -I$(KF)/Solid -I$(KF)/KItemViews -I$(KF)/KCompletion -I$(KF)/KIOWidgets -I$(KF)/KService
libaethernav.so: nav.cpp
	/usr/lib/qt6/moc $(shell pkg-config --cflags-only-I Qt6Widgets Qt6Xml Qt6DBus) nav.cpp -o nav.moc
	g++ $(FLAGS) nav.cpp -o $@.new $(shell pkg-config --libs Qt6Widgets Qt6Xml Qt6DBus) -lKF6KIOFileWidgets -lKF6KIOGui -lKF6KIOCore -lKF6Bookmarks -lKF6Solid -Wl,--no-undefined && mv $@.new $@
install: libaethernav.so
	mkdir -p $(DEST) && cp libaethernav.so $(DEST)/.new && mv $(DEST)/.new $(DEST)/libaethernav.so
.PHONY: install
