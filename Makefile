.PHONY: install test build-ios package-ios-tests xtool-image

# Set inside the xtool image, see .github/xtool/Containerfile
DARWIN_SDK ?= $(HOME)/.swiftpm/swift-sdks/darwin.artifactbundle
XTOOL_IMAGE ?= localhost/xtool-ios:27.1

# The same invocation `xtool dev build` uses. xtool itself only builds apps, not libraries.
IOS_BUILD = PATH="$(DARWIN_SDK)/toolset/bin:$$PATH" \
	XCODE_EXTRA_PLATFORM_FOLDERS="$(DARWIN_SDK)/Developer/Platforms" \
	swift build --toolset "$(DARWIN_SDK)/toolset-swb.json"

install:
	gem install bundler --install-dir vendor/gems
	bundle config set path 'vendor/bundle'
	bundle install

import:
	./import.sh

clean:
	rm -rf vendor/
	rm -rf Pods/

test:
	swift build && swift test

build-ios:
	$(IOS_BUILD) --triple arm64-apple-ios -c release --scratch-path .build/ios

package-ios-tests:
	$(IOS_BUILD) --triple arm64-apple-ios-simulator --build-tests \
		-debug-info-format none --scratch-path .build/ios-tests
	# Without a certificate rcodesign signs ad hoc, which is all the simulator needs
	rcodesign sign .build/ios-tests/out/Products/Debug-iphonesimulator/RFIBANHelperTests.xctest
	tar -czf .build/ios-tests.tar.gz \
		-C "$(CURDIR)/.build/ios-tests/out/Products/Debug-iphonesimulator" RFIBANHelperTests.xctest \
		-C "$(CURDIR)/.github/xtool" RFIBANHelperTests.xctestrun

xtool-image:
	@test -f "$(XCODE_XIP)" || { echo "Usage: make xtool-image XCODE_XIP=/path/to/Xcode.xip"; exit 1; }
	podman build --security-opt label=disable -v "$(abspath $(XCODE_XIP)):/Xcode.xip:ro" \
		-t "$(XTOOL_IMAGE)" .github/xtool

validate:
	bundle exec pod lib lint --quick --allow-warnings

publish:
	bundle exec pod trunk push RFIBAN-Helper.podspec --allow-warnings
