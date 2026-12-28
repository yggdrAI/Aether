# The "aether" style for KDE's apps. Rebuild only if a new Qt says it cannot load it: make -C ~/.local/share/aether-files/style install
DEST ?= $(HOME)/.local/lib/qt6/plugins/styles
FLAGS = -O2 -fPIC -shared -std=c++20 $(shell pkg-config --cflags Qt6Widgets)
libaetherstyle.so: style.cpp aether.json
	/usr/lib/qt6/moc $(shell pkg-config --cflags-only-I Qt6Widgets) style.cpp -o style.moc
	g++ $(FLAGS) style.cpp -o $@.new $(shell pkg-config --libs Qt6Widgets) && mv $@.new $@
install: libaetherstyle.so
	mkdir -p $(DEST) && cp libaetherstyle.so $(DEST)/.new && mv $(DEST)/.new $(DEST)/libaetherstyle.so
.PHONY: install
