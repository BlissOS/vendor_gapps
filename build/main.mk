# build paths
TOPDIR := .
BUILD_SYSTEM := $(TOPDIR)/build
BUILD_GAPPS := $(BUILD_SYSTEM)/gapps.py
OUTDIR := $(TOPDIR)/out
LOG_BUILD := /tmp/gapps_log

distclean:
	@rm -fr $(OUTDIR)
	@echo "Output removed! Ready for a clean build"

gapps_arm:
	@echo "Compiling GApps for arm..."
	@$(BUILD_GAPPS) arm 2>&1

gapps_arm64:
	@echo "Compiling GApps for arm64..."
	@$(BUILD_GAPPS) arm64 2>&1

gapps_x86_64:
	@echo "Compiling GApps for x86_64..."
	@$(BUILD_GAPPS) x86_64 2>&1

gapps_all: gapps_arm gapps_arm64 gapps_x86_64

release:
	@bash scripts/release.sh $(RELEASE_ARGS)
