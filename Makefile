.PHONY: all help verify build-bridge build-demos evidence test clean release

all: verify build-demos

help:
	@echo "Available commands"
	@echo "  make verify       # Check that the build tools are available"
	@echo "  make build-bridge # Build the starter project in src/libmetal_bridge"
	@echo "  make build-demos  # Build the graphics demos in src/demos"
	@echo "  make evidence     # Collect demo results"
	@echo "  make test         # Show the status of the test tools"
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
	@echo "The Phase 6 test command is still under development. See src/tests/README.md."

clean:
	@rm -rf src/libmetal_bridge/build build/
	@$(MAKE) -C src/demos clean

release:
	@$(MAKE) build-bridge
	@$(MAKE) build-demos
	@echo "Built the bridge and demos. This target does not package the Mac app."
