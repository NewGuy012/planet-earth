.PHONY: assets build test app dmg install verify clean

assets:
	swift scripts/prepare-assets.swift

build:
	swift build

test:
	swift test

app:
	./scripts/package-app.sh

dmg:
	./scripts/package-app.sh --dmg

install:
	./scripts/package-app.sh --dmg --install

verify:
	shasum -a 256 -c Sources/AtlasCore/Resources/manifest.sha256
	swift test
	codesign --verify --deep --strict --verbose=2 build/PlanetEarth.app
	codesign -d --entitlements :- build/PlanetEarth.app

clean:
	rm -rf .build build .tmp-assets
