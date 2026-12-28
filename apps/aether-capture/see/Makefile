# Built by install.sh against the installed Hyprland headers
CXXFLAGS ?= -O2
FLAGS = -shared -fPIC -std=c++2b -Wno-c++11-narrowing --no-gnu-unique
INC = $(shell pkg-config --cflags pixman-1 libdrm hyprland libinput libudev wayland-server xkbcommon cairo)
OUT ?= aether-see.so
$(OUT): see.o
	g++ $(FLAGS) $^ -o $@.new && mv $@.new $@
	printf '#include <hyprland/src/version.h>\nGIT_COMMIT_HASH\n' | g++ -E -P $(INC) -xc++ - | tail -n1 | tr -d '" ' > $@.version
	grep -qE '^[0-9a-f]{40}$$' $@.version
%.o: %.cpp /usr/include/hyprland/src/version.h
	g++ $(CXXFLAGS) $(FLAGS) $(INC) -c $< -o $@
clean:
	rm -f *.o $(OUT) $(OUT).version
