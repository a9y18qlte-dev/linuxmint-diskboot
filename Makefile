SHELL := /usr/bin/env bash

PREFIX     ?= /usr/local
BINDIR     ?= $(PREFIX)/bin
LIBDIR     ?= $(PREFIX)/lib/linuxmint-diskboot
DATADIR    ?= $(PREFIX)/share
DOCDIR     ?= $(DATADIR)/doc/linuxmint-diskboot
CONFDIR    ?= /etc
BASHCOMPDIR ?= $(DATADIR)/bash-completion/completions
ZSHCOMPDIR  ?= $(DATADIR)/zsh/site-functions
FISHCOMPDIR ?= $(DATADIR)/fish/vendor_completions.d
DESTDIR    ?=

VERSION := $(shell sed -n 's/^readonly PROJECT_VERSION="\([^"]*\)"/\1/p' lib/common.sh)

SHELL_FILES := bin/linuxmint-diskboot \
	$(wildcard lib/*.sh) \
	$(wildcard lib/loaders/*.sh) \
	tests/run.sh \
	tests/integration.sh \
	install.sh \


.PHONY: all help check lint test integration install uninstall version clean

all: help

help:
	@printf '%s\n' \
		'Usage: make [target]' \
		'' \
		'Targets:' \
		'  check       Run ShellCheck and the test suite' \
		'  lint        Run ShellCheck on every script' \
		'  test        Run the hermetic test suite' \
		'  integration Read-only checks against a real ISO (see CONTRIBUTING.md)' \
		'  install     Install the tool (PREFIX=$(PREFIX))' \
		'  uninstall   Remove the installed files' \
		'  version     Print the version' \
		'  clean       Remove generated files'

check: lint test

lint:
	@command -v shellcheck >/dev/null 2>&1 || { \
		printf 'error: shellcheck is required (apt install shellcheck)\n' >&2; exit 1; }
	shellcheck -x $(SHELL_FILES)

test:
	bash tests/run.sh

integration:
	@test -n "$${LINUXMINT_DISKBOOT_ISO:-}" || { \
		printf 'error: set LINUXMINT_DISKBOOT_ISO and LINUXMINT_DISKBOOT_STORE\n' >&2; exit 1; }
	sudo tests/integration.sh

install:
	@test -n "$(VERSION)" || { printf 'error: cannot read the version\n' >&2; exit 1; }
	install -d "$(DESTDIR)$(BINDIR)" "$(DESTDIR)$(LIBDIR)/loaders"
	install -m 755 bin/linuxmint-diskboot "$(DESTDIR)$(BINDIR)/linuxmint-diskboot"
	install -m 644 lib/*.sh "$(DESTDIR)$(LIBDIR)/"
	install -m 644 lib/loaders/*.sh "$(DESTDIR)$(LIBDIR)/loaders/"
	install -d "$(DESTDIR)$(CONFDIR)"
	install -m 644 config/linuxmint-diskboot.conf.example \
		"$(DESTDIR)$(CONFDIR)/linuxmint-diskboot.conf.example"
	install -d "$(DESTDIR)$(BASHCOMPDIR)" "$(DESTDIR)$(ZSHCOMPDIR)" "$(DESTDIR)$(FISHCOMPDIR)"
	install -m 644 completions/linuxmint-diskboot.bash \
		"$(DESTDIR)$(BASHCOMPDIR)/linuxmint-diskboot"
	install -m 644 completions/_linuxmint-diskboot \
		"$(DESTDIR)$(ZSHCOMPDIR)/_linuxmint-diskboot"
	install -m 644 completions/linuxmint-diskboot.fish \
		"$(DESTDIR)$(FISHCOMPDIR)/linuxmint-diskboot.fish"
	install -d "$(DESTDIR)$(DOCDIR)"
	install -m 644 README.md README.es.md CHANGELOG.md LICENSE \
		"$(DESTDIR)$(DOCDIR)/"
	install -m 644 docs/*.md "$(DESTDIR)$(DOCDIR)/"
	@printf 'Installed linuxmint-diskboot %s\n' "$(VERSION)"

uninstall:
	rm -f "$(DESTDIR)$(BINDIR)/linuxmint-diskboot"
	rm -rf "$(DESTDIR)$(LIBDIR)"
	rm -f "$(DESTDIR)$(BASHCOMPDIR)/linuxmint-diskboot"
	rm -f "$(DESTDIR)$(ZSHCOMPDIR)/_linuxmint-diskboot"
	rm -f "$(DESTDIR)$(FISHCOMPDIR)/linuxmint-diskboot.fish"
	rm -rf "$(DESTDIR)$(DOCDIR)"
	@printf 'Removed linuxmint-diskboot. The config in %s and the ISO files were kept.\n' "$(CONFDIR)"

version:
	@printf '%s\n' "$(VERSION)"

clean:
	rm -rf build dist
