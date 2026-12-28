.PHONY: sprite-data sprites-snow help l10n-check test-town audio audio-check music music-check generate build gamedata gamedata-check test test-coverage test-scenarios test-citycore-framework-free test-cli-no-audio test-audio-manifest lint format hooks clean sprites-venv sprites-test sprites sprites-verify sprites-content sprites-art-verify sprites-svg-verify sprites-check sprites-check-rich app-icon

WORKSPACE := Citybuilder.xcworkspace
PROJECT := Citybuilder.xcodeproj
SCHEME_IOS := CitybuilderiOS
SCHEME_MAC := CitybuilderMac
SCHEME_TV := CitybuilderTV
SCHEME_CLI := citybuilder-cli
# First available iPhone simulator; override with `make build IOS_SIM="iPhone 17"`.
IOS_SIM ?= $(shell xcrun simctl list devices available 2>/dev/null | grep -m1 'iPhone' | sed -E 's/^ +//; s/ [(][0-9A-F-]+[)].*//')
DESTINATION_IOS := platform=iOS Simulator,name=$(IOS_SIM)
# `xcrun swift` picks the toolchain that matches the active Xcode SDK; a
# bare `swift` on PATH may be a different toolchain that fails to build.
SWIFT ?= xcrun swift
DESTINATION_MAC := platform=macOS
DESTINATION_TV := generic/platform=tvOS Simulator
CITYCORE := Packages/CityCore
# The Python the audio generators run on; the music renderer needs numpy.
PYTHON ?= python3

# The art pipeline's Python side (scripts/art): SVG terrain and roads, finalize and compare.
SPRITES_VENV := .venv/sprites
SPRITES_PY := $(SPRITES_VENV)/bin/python
SPRITES_PIPELINE_DIR := scripts

help:
	@echo "Targets:"
	@echo "  generate         Run xcodegen to regenerate the Xcode project"
	@echo "  build            Build all schemes (iOS, macOS, tvOS, CLI)"
	@echo "  gamedata         Regenerate CityCore's catalogs from the game-data packs"
	@echo "  gamedata-check   Fail when the committed catalogs differ from the packs"
	@echo "  test             Run all swift-testing suites across packages"
	@echo "  test-coverage    Enforce CityCore coverage floors + diff-cover"
	@echo "  test-scenarios   Verify every spec scenario maps to a test"
	@echo "  l10n-check       Fail when a catalog key lacks reviewed German or breaks a glossary rule"
	@echo "  test-town        Rebuild the big town Settings offers for speed tests"
	@echo "  audio            Render the procedural sounds into Resources/Audio"
	@echo "  audio-check      Fail when a committed sound differs from its recipe"
	@echo "  music            Render the original music into Resources/Audio/music"
	@echo "  music-check      Fail when committed music differs from its score"
	@echo "  app-icon         Render the iOS, macOS and tvOS app icons from the IsoKit house"
	@echo "  lint             Run SwiftLint in strict mode"
	@echo "  format           Run SwiftFormat across the repo"
	@echo "  hooks            Install pre-commit / commit-msg / pre-push hooks"
	@echo "  clean            Remove derived data and build artifacts"

generate:
	xcodegen generate

build: generate
	set -o pipefail; xcodebuild -project $(PROJECT) -scheme $(SCHEME_IOS) -destination '$(DESTINATION_IOS)' build | xcbeautify
	set -o pipefail; xcodebuild -project $(PROJECT) -scheme $(SCHEME_MAC) -destination '$(DESTINATION_MAC)' build | xcbeautify
	set -o pipefail; xcodebuild -project $(PROJECT) -scheme $(SCHEME_TV) -destination '$(DESTINATION_TV)' build | xcbeautify
	$(SWIFT) build --package-path $(CITYCORE)

gamedata:
	SWIFT="$(SWIFT)" scripts/gamedata-gen.sh generate

gamedata-check:
	SWIFT="$(SWIFT)" scripts/gamedata-gen.sh generate --check

test:
	$(SWIFT) test --package-path $(CITYCORE) --enable-code-coverage
	$(SWIFT) test --package-path Packages/GameDataGen
	$(SWIFT) test --package-path Packages/CityPersistence --enable-code-coverage
	$(SWIFT) test --package-path Packages/CityUI --enable-code-coverage
	$(SWIFT) test --package-path Packages/CityRender2D --enable-code-coverage
	$(SWIFT) test --package-path Packages/CityRender3D --enable-code-coverage
	$(SWIFT) test --package-path Packages/CityAudio --enable-code-coverage
	$(SWIFT) test --package-path Tools/L10nCheck

test-coverage:
	./scripts/check-coverage.sh

test-scenarios:
	$(SWIFT) ./scripts/check-scenario-coverage.swift --self-test
	$(SWIFT) ./scripts/check-scenario-coverage.swift

l10n-check:
	$(SWIFT) run -q --package-path Tools/L10nCheck l10n-check .

test-citycore-framework-free:
	./scripts/check-no-apple-ui-imports.sh

test-cli-no-audio:
	./scripts/check-cli-no-audio.sh

# The town behind Settings' "Open test town", written by the generator in CityShellTests.
# Deterministic hashing keeps the file the same from one run to the next.
test-town:
	WRITE_TEST_TOWN=1 SWIFT_DETERMINISTIC_HASHING=1 $(SWIFT) test --package-path Packages/CityUI --filter TestTownGenerator

audio:
	cd scripts && $(PYTHON) -m audio.generate

audio-check:
	cd scripts && $(PYTHON) -m audio.generate --check

# The music renderer needs numpy (pinned in scripts/requirements.txt).
music:
	cd scripts && $(PYTHON) -m audio.music.render

music-check:
	cd scripts && $(PYTHON) -m audio.music.render --check

test-audio-manifest:
	$(SWIFT) ./scripts/check-audio-manifest.swift

lint:
	@if find Apps CLI Packages -name '*.swift' -print -quit 2>/dev/null | grep -q .; then \
		swiftlint --strict --quiet; \
	else \
		echo "lint: no Swift sources yet — skipping"; \
	fi

format:
	@if find Apps CLI Packages -name '*.swift' -print -quit 2>/dev/null | grep -q .; then \
		swiftformat .; \
	else \
		echo "format: no Swift sources yet — skipping"; \
	fi

hooks:
	pre-commit install
	pre-commit install --hook-type commit-msg
	pre-commit install --hook-type pre-push

sprites-venv:
	python3 -m venv $(SPRITES_VENV)
	$(SPRITES_VENV)/bin/pip install --upgrade pip
	$(SPRITES_VENV)/bin/pip install --no-binary Pillow -r scripts/requirements.txt

sprites-test:
	cd $(SPRITES_PIPELINE_DIR) && ../$(SPRITES_PY) -m pytest tests

# The art pipeline (capability iso-art-kit): IsoKit renders buildings and units, the SVG
# generator draws terrain and icons, and art.finalize quantizes both into the atlases.
# Only catalog entries with source = "isokit" or "svg" are rendered; every other entry keeps
# its committed PNGs until its family migrates. Needs a Mac GPU and rsvg-convert.
ISOKIT := $(SWIFT) run -q --package-path Tools/IsoKit isokit
ART_DIR := $(CURDIR)/.build/art
CATALOG := $(CURDIR)/Resources/Sprites.style/catalog

sprites:
	rm -rf $(ART_DIR)/raw
	$(ISOKIT) render --catalog $(CATALOG) --out $(ART_DIR)/raw
	cd $(SPRITES_PIPELINE_DIR) && ../$(SPRITES_PY) -m art.svg_sprites --catalog $(CATALOG) --out $(ART_DIR)/raw
	cd $(SPRITES_PIPELINE_DIR) && ../$(SPRITES_PY) -m art.finalize $(ART_DIR)/raw $(CURDIR)/Resources
	$(MAKE) sprite-data

# Winter's overlays: the same recipes rendered with snow and without, then only the difference kept,
# in one atlas per age. The richer look's geometry is slow in debug, so this builds for release.
sprites-snow:
	$(SWIFT) run -q -c release --package-path Tools/IsoKit isokit render --snow --catalog $(CATALOG) --out $(ART_DIR)/snow-winter
	$(SWIFT) run -q -c release --package-path Tools/IsoKit isokit render --catalog $(CATALOG) --out $(ART_DIR)/snow-summer \
		--only $$(ls $(ART_DIR)/snow-winter | sed -E 's/(-(operational|constructing)-[0-9]+)?(@2x)?\.png$$//' | sort -u | paste -sd, -)
	cd $(SPRITES_PIPELINE_DIR) && ../$(SPRITES_PY) -m art.snow_overlay $(ART_DIR)/snow-summer $(ART_DIR)/snow-winter $(CURDIR)/Resources

# What ships instead of reading textures back: roof lines, light art and cover masks, ground tiles, HUD icons.
sprite-data:
	UPDATE_SPRITE_DATA=1 $(SWIFT) test --package-path Packages/CityRender2D --filter 'roofLinesMatchTheSprites|nightLightDataMatchesTheSprites|groundTilesMatchTheSprites|iconArtMatchesTheSprites'

# Re-render the migrated entries and compare each raw render with its committed (indexed)
# atlas PNG within the design-D5 tolerance. GPU renders and quantization never match byte for
# byte, so this runs locally (and in family PRs' test plans), never as a byte check in CI.
sprites-art-verify:
	rm -rf $(ART_DIR)/verify-raw
	$(ISOKIT) render --catalog $(CATALOG) --out $(ART_DIR)/verify-raw
	cd $(SPRITES_PIPELINE_DIR) && ../$(SPRITES_PY) -m art.svg_sprites --catalog $(CATALOG) --out $(ART_DIR)/verify-raw
	cd $(SPRITES_PIPELINE_DIR) && ../$(SPRITES_PY) -m art.compare $(ART_DIR)/verify-raw $(CURDIR)/Resources

# The SVG half of the tolerance check: terrain, transitions and roads need no GPU, so CI runs it.
sprites-svg-verify:
	rm -rf $(ART_DIR)/svg-raw
	cd $(SPRITES_PIPELINE_DIR) && ../$(SPRITES_PY) -m art.svg_sprites --catalog $(CATALOG) --out $(ART_DIR)/svg-raw
	cd $(SPRITES_PIPELINE_DIR) && ../$(SPRITES_PY) -m art.compare $(ART_DIR)/svg-raw $(CURDIR)/Resources

# Recipe/catalog agreement and cell fit, without a GPU.
sprites-check:
	$(ISOKIT) check --catalog $(CATALOG)

# The same checks in the richer look. Release build: the look's geometry is slow in debug.
sprites-check-rich:
	$(SWIFT) run -q -c release --package-path Tools/IsoKit isokit check --catalog $(CATALOG) --look rich

# Tolerance check of the art pipeline, then the content gate.
sprites-verify: sprites-art-verify sprites-content

sprites-content:
	$(SWIFT) run -q --package-path Packages/CityRender2D sprite-content-gate Resources

# The app icon for iOS, macOS and tvOS: the IsoKit house at 8x on a grass plot (scripts/art/app_icon.py).
# Needs a Mac GPU; the icons are committed, so CI never runs it.
app-icon:
	rm -rf $(ART_DIR)/app-icon
	$(ISOKIT) render --catalog $(CATALOG) --only building-house-tier2 --scales 8 --out $(ART_DIR)/app-icon
	cd $(SPRITES_PIPELINE_DIR) && ../$(SPRITES_PY) -m art.app_icon --house $(ART_DIR)/app-icon/building-house-tier2@8x.png --repo $(CURDIR)

clean:
	rm -rf .build DerivedData $(PROJECT) $(WORKSPACE)
	find Packages -name .build -type d -prune -exec rm -rf {} +
