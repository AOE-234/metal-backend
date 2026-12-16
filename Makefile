.PHONY: all help verify build-bridge build-demos evidence test clean release

all: verify build-demos

help:
	@echo "Available commands"
	@echo "  make verify       # Check that the build tools are available"
	@echo "  make build-bridge # Build the starter project in src/libmetal_bridge"
	@echo "  make build-demos  # Build the graphics demos in src/demos"
	@echo "  make evidence     # Collect demo results"
	@echo "  make test         # Check Mac downloads and project records offline"
	@echo "  make clean        # Remove build output"

verify:
	@bash tools/tools-verify.sh

build-bridge:
	@cmake -S src/libmetal_bridge -B src/libmetal_bridge/build
	@cmake --build src/libmetal_bridge/build

build-demos:
	@$(MAKE) -C src/demos build-demos

evidence:
	@$(MAKE) -C src/demos evidence

test:
	@cd smash-couch/downloads && shasum -a 256 -c SHA256SUMS
	@set -e; for archive in smash-couch/downloads/*.zip; do unzip -tqq "$$archive"; done
	@python3 -B tools/verify_progress.py
	@echo "The downloads and records passed. No app or game was started."

clean:
	@rm -rf src/libmetal_bridge/build build/
	@$(MAKE) -C src/demos clean

release:
	@$(MAKE) build-bridge
	@$(MAKE) build-demos
	@echo "Built the bridge and demos. This target does not package the Mac app."
