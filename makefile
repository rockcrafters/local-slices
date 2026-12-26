.SUFFIXES:

# rockcraft's make plugin runs a plain make, and then make install
.DEFAULT_GOAL := all

SLICES ?= $(CRAFT_PROJECT_DIR)/slices
RELEASE ?= $(shell . /etc/os-release && echo "$${ID}-$${VERSION_ID}")

.PHONY: help
help:  ## Show this help
	@awk 'BEGIN {FS = ":.*?## "} /^##@/ {printf "\n\033[1m%s\033[0m\n", substr($$0, 5)} /^[a-zA-Z0-9_.\/-]+:.*?## / {printf "  \033[36m%-14s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

.PHONY: all
all:  ## Clone chisel-releases and add the slices (set SLICES=.. RELEASE=..)
	git clone -q --depth 1 --branch "$(RELEASE)" https://github.com/canonical/chisel-releases.git
	./apply-slices "$(SLICES)" chisel-releases

.PHONY: install
install:  ## Copy the result into DESTDIR
	mkdir -p "$(DESTDIR)/local-slices"
	cp -R bin chisel-releases "$(DESTDIR)/local-slices/"

.PHONY: lint
lint:  ## Run shellcheck
	shellcheck apply-slices bin/* test.bats

.PHONY: test
test:  ## Run the tests (needs bats)
	bats test.bats
