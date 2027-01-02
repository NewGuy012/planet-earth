SHELL := /bin/bash
DEV_DIR ?= $(shell [ -d /Applications/Xcode.app/Contents/Developer ] && echo /Applications/Xcode.app/Contents/Developer || xcode-select -p)

.PHONY: assets build test app dmg install verify clean

assets:
	DEVELOPER_DIR="$(DEV_DIR)" swift scripts/prepare-assets.swift

build:
	DEVELOPER_DIR="$(DEV_DIR)" swift build

test:
	DEVELOPER_DIR="$(DEV_DIR)" swift test

app:
	DEVELOPER_DIR="$(DEV_DIR)" ./scripts/package-app.sh

dmg:
	DEVELOPER_DIR="$(DEV_DIR)" ./scripts/package-app.sh --dmg

install:
	DEVELOPER_DIR="$(DEV_DIR)" ./scripts/package-app.sh --install

verify: app
	shasum -a 256 -c Packaging/resources.sha256
	@diff -u <(awk '{print $$2}' Packaging/resources.sha256 | LC_ALL=C sort) <(find Sources/AtlasCore/Resources -type f ! -name '.*' | LC_ALL=C sort)
	DEVELOPER_DIR="$(DEV_DIR)" swift test
	codesign --verify --deep --strict --verbose=2 build/PlanetEarth.app
	codesign -d --entitlements - --xml build/PlanetEarth.app
	@if nm -a build/PlanetEarth.app/Contents/MacOS/PlanetEarth | grep -q '/Users/'; then echo "ERROR: leaked local paths in release binary" >&2; exit 1; fi

clean:
	rm -rf .build build .tmp-assets
