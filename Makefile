# Сборка без Xcode: только Command Line Tools.
# SDK по умолчанию (27.x) не годится: @State там макрос, а его плагина в Command Line Tools нет.
CLT := /Library/Developer/CommandLineTools
ifneq ($(wildcard $(CLT)/SDKs/MacOSX26.5.sdk),)
export SDKROOT := $(CLT)/SDKs/MacOSX26.5.sdk
endif
TESTFLAGS := -Xswiftc -plugin-path -Xswiftc $(CLT)/usr/lib/swift/host/plugins/testing

APP := build/QRCam.app
DEST := /Applications/QRCam.app
# для раздачи: make app ARCHS="--arch arm64 --arch x86_64"
ARCHS :=
DMG := build/QRCam.dmg
BIN = $(shell swift build -c release $(ARCHS) --show-bin-path)/qrcam

.PHONY: build test app install run screenshots release

build:
	swift build -c release $(ARCHS)

test:
	swift test $(TESTFLAGS)

app: build
	rm -rf "$(APP)"
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	cp resources/icon.icns "$(APP)/Contents/Resources/icon.icns"
	cp "$(BIN)" "$(APP)/Contents/MacOS/qrcam"
	cp resources/Info.plist "$(APP)/Contents/Info.plist"
	codesign --force --sign - -r='designated => identifier "ru.takzhanov.qrcam"' "$(APP)"

install: test app
	rm -rf "$(DEST)"
	ditto "$(APP)" "$(DEST)"

run: app
	open "$(APP)"

# картинки для README и страницы: только выдуманные данные, камера не нужна
screenshots: app
	tools/screenshots.sh "$(APP)/Contents/MacOS/qrcam"

# образ для скачивания (Apple Silicon и Intel), без подписи Apple; прикладывается к релизу на GitHub
release: test
	$(MAKE) app ARCHS="--arch arm64 --arch x86_64"
	rm -rf build/dmg "$(DMG)"
	mkdir -p build/dmg
	ditto "$(APP)" build/dmg/QRCam.app
	ln -s /Applications build/dmg/Applications
	cp "resources/Как открыть.txt" LICENSE build/dmg/
	hdiutil create -quiet -volname QRCam -srcfolder build/dmg -format UDZO "$(DMG)"
	rm -rf build/dmg
