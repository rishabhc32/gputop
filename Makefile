PREFIX ?= $(HOME)/.local

build:
	swift build --configuration release

test:
	swift test

format:
	swift format --in-place --recursive Package.swift Sources Tests

install: build
	install -d $(PREFIX)/bin
	install "$$(swift build --configuration release --show-bin-path)/gputop" $(PREFIX)/bin/gputop

uninstall:
	rm -f $(PREFIX)/bin/gputop

.PHONY: build test format install uninstall
