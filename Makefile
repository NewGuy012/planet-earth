DEV_DIR ?= $(shell [ -d /Applications/Xcode.app/Contents/Developer ] && echo /Applications/Xcode.app/Contents/Developer || xcode-select -p)

.PHONY: assets build test app dmg install verify clean

assets:
	DEVELOPER_DIR="$(DEV_DIR)" swift scripts/prepare-assets.swift

build:
	DEVELOPER_DIR="$(DEV_DIR)" swift build

test:
	DEVELOPER_DIR="$(DEV_DIR)" swift test

app:
	./scripts/package-app.sh

dmg:
	./scripts/package-app.sh --dmg

install:
	./scripts/package-app.sh --install

verify:
	shasum -a 256 -c Sources/AtlasCore/Resources/manifest.sha256
	DEVELOPER_DIR="$(DEV_DIR)" swift test
	codesign --verify --deep --strict --verbose=2 build/PlanetEarth.app
	codesign -d --entitlements - build/PlanetEarth.app

clean:
	rm -rf .build build .tmp-assets
