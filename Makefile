SDK_INCLUDE=scs_sdk_1_17/include
STEAM_GAMES=$(HOME)/Library/Application Support/Steam/steamapps/common
GAME_APPS="$(STEAM_GAMES)/American Truck Simulator/American Truck Simulator.app" "$(STEAM_GAMES)/Euro Truck Simulator 2/Euro Truck Simulator 2.app"

# The game binary is x86_64 only (runs under Rosetta on Apple Silicon).
virtualtruck.so: virtualtruck.cpp
	clang++ -arch x86_64 -std=c++17 -O2 -Wall -fPIC -shared -Wl,-install_name,$@ -I$(SDK_INCLUDE) -o $@ $< -lcurl

# Without the App Management permission macOS does not let the terminal write into the game bundle, only the user in Finder.
install: virtualtruck.so
	@failed=; for app in $(GAME_APPS); do \
		plugins="$$app/Contents/MacOS/plugins"; \
		if [ ! -d "$$app" ]; then echo "skipped, not installed: $$app"; \
		elif mkdir -p "$$plugins" && cp virtualtruck.so "$$plugins/virtualtruck.new" && mv -f "$$plugins/virtualtruck.new" "$$plugins/virtualtruck.so"; then echo "installed: $$app"; \
		else \
			failed=1; echo "NOT installed: $$app"; \
			if [ -d "$$plugins" ]; then open "$$plugins"; \
			else open "$$app/Contents/MacOS"; echo "Create a plugins folder in its opened MacOS folder first."; fi; \
		fi; \
	done; \
	if [ "$$failed" ]; then \
		open -R virtualtruck.so; \
		echo; echo "Finder has opened: copy the selected virtualtruck.so (Cmd+C) and paste it into the plugins window of each game (Cmd+V)."; \
		exit 1; \
	fi

uninstall:
	@for app in $(GAME_APPS); do rm -f "$$app/Contents/MacOS/plugins/virtualtruck.so"; done

clean:
	rm -f virtualtruck.so

.PHONY: install uninstall clean
