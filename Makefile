BUILD := .build
BIN := $(BUILD)/three-finger-tabs
SOURCES := $(wildcard Sources/*.swift)
SWIFTC := xcrun swiftc -swift-version 6 -module-cache-path $(BUILD)/modules
.PHONY: all test check clean

all: $(BIN)

$(BUILD):
	mkdir -p $@

$(BUILD)/Version.swift: VERSION | $(BUILD)
	@grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+([+-][A-Za-z0-9.-]+)?$$' VERSION
	printf 'let buildVersion = "%s"\n' "$$(cat VERSION)" > $@

$(BIN): $(SOURCES) Sources/Bridge.h Sources/mt.h $(BUILD)/Version.swift
	$(SWIFTC) -O -import-objc-header Sources/Bridge.h $(SOURCES) $(BUILD)/Version.swift -o $@

$(BUILD)/tests: Sources/DesktopFocus.swift Sources/Gesture.swift Sources/GestureRouter.swift Sources/DeviceSession.swift \
                Tests/GestureTests.swift Tests/DeviceTests.swift | $(BUILD)
	$(SWIFTC) $^ -o $@

test: $(BUILD)/tests
	./$(BUILD)/tests

check: $(BIN)
	$(BIN) --version
	$(BIN) --validate Config/three-finger-tabs-config.json
	Tests/Configuration.sh
	Tests/Packaging.sh

clean:
	rm -rf .build

.PHONY: stage install update rollback status restart uninstall
stage install update: test check
	Scripts/manage.sh $@

rollback status restart uninstall:
	Scripts/manage.sh $@
