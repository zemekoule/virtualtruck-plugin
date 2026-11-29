SDK_INCLUDE=scs_sdk_1_17/include
STEAM_GAMES=$(HOME)/Library/Application Support/Steam/steamapps/common
GAME_APPS="$(STEAM_GAMES)/American Truck Simulator/American Truck Simulator.app" "$(STEAM_GAMES)/Euro Truck Simulator 2/Euro Truck Simulator 2.app"

# The game binary is x86_64 only (runs under Rosetta on Apple Silicon).
virtualtruck.so: virtualtruck.cpp
	clang++ -arch x86_64 -std=c++17 -O2 -Wall -fPIC -shared -Wl,-install_name,$@ -I$(SDK_INCLUDE) -o $@ $< -lcurl

install: virtualtruck.so
	@for app in $(GAME_APPS); do \
		if [ -d "$$app" ]; then mkdir -p "$$app/Contents/MacOS/plugins" && cp virtualtruck.so "$$app/Contents/MacOS/plugins/" && echo "installed: $$app"; \
		else echo "skipped, not installed: $$app"; fi; \
	done

uninstall:
	@for app in $(GAME_APPS); do rm -f "$$app/Contents/MacOS/plugins/virtualtruck.so"; done

clean:
	rm -f virtualtruck.so

.PHONY: install uninstall clean
