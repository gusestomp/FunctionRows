PROJECT := FunctionRows.xcodeproj
SCHEME := FunctionRows
BUILD_DIR := build
APP := $(BUILD_DIR)/Build/Products/Release/FunctionRows.app

.PHONY: all generate build run clean e2e

all: build

$(PROJECT): project.yml
	xcodegen

generate: $(PROJECT)

build: $(PROJECT)
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Release \
		-derivedDataPath $(BUILD_DIR) build -quiet
	@echo "Built: $(APP)/Contents/MacOS/FunctionRows"

build-debug: $(PROJECT)
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Debug \
		-derivedDataPath $(BUILD_DIR) build -quiet
	@echo "Built: $(BUILD_DIR)/Build/Products/Debug/FunctionRows.app/Contents/MacOS/FunctionRows"

run: build
	open "$(APP)"

clean:
	rm -rf $(BUILD_DIR) $(PROJECT)

icon:
	swiftc -o /tmp/generate-icon Scripts/generate-icon.swift -framework Cocoa && /tmp/generate-icon

e2e: build
	Scripts/e2e-test.sh "$(APP)"
