.SUFFIXES:

# rockcraft's make plugin runs a plain make, and then make install
.DEFAULT_GOAL := chisel-releases

SLICES ?= $(CRAFT_PROJECT_DIR)/slices
RELEASE ?= $(shell . /etc/os-release && echo "$${ID}-$${VERSION_ID}")
REPO ?= https://github.com/canonical/chisel-releases.git

.PHONY: help
help:  ## Show this help
	@awk 'BEGIN {FS = ":.*?## "} /^##@/ {printf "\n\033[1m%s\033[0m\n", substr($$0, 5)} /^[a-zA-Z0-9_.\/-]+:.*?## / {printf "  \033[36m%-16s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

##@ build

chisel-releases: apply-slices makefile $(wildcard $(SLICES)/*)  ## Clone chisel-releases and add the slices (set SLICES=.. RELEASE=.. REPO=..)
	rm -rf chisel-releases chisel-releases.tmp
	git clone -q --depth 1 --branch "$(RELEASE)" "$(REPO)" chisel-releases.tmp
	./apply-slices "$(SLICES)" chisel-releases.tmp
	rm -rf chisel-releases.tmp/.git
	mv chisel-releases.tmp chisel-releases

.PHONY: install
install: chisel-releases  ## Copy it into DESTDIR
	$(if $(DESTDIR),,$(error DESTDIR is not set))
	mkdir -p "$(DESTDIR)"
	cp -R chisel-releases "$(DESTDIR)/"

.PHONY: clean
clean:  ## Remove it
	rm -rf chisel-releases chisel-releases.tmp

##@ checks

.PHONY: lint
lint:  ## Run shellcheck
	shellcheck apply-slices test.sh

.PHONY: test
test:  ## Run the tests
	./test.sh

.PHONY: verify
verify: lint test  ## Run all checks
