# Builds the icon theme "Aether Glass" from Material Symbols and the installed Breeze names: make OUT=folder/aether-glass
OUT ?= aether-glass
glyphs: glyphs.cpp
	g++ -O2 -fPIC $(shell pkg-config --cflags Qt6Gui) $< -o $@ $(shell pkg-config --libs Qt6Gui)
theme: glyphs build.py
	python3 build.py $(OUT)
clean:
	rm -f glyphs
.PHONY: theme clean
