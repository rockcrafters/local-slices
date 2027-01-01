#!/usr/bin/env bats

bats_require_minimum_version 1.5.0

setup() {
    cd "${BATS_TEST_TMPDIR}" || return
    git init -q release
    mkdir release/slices slices
    printf 'package: old\nslices:\n  bins:\n' >release/slices/old.yaml
}

apply_slices() {
    "${BATS_TEST_DIRNAME}/apply-slices" slices release
}

write_patch() {
    cat >slices/old.patch <<'EOF'
--- a/slices/old.yaml
+++ b/slices/old.yaml
@@ -1,3 +1,4 @@
 package: old
 slices:
   bins:
+  libs:
EOF
}

@test "adds a new package" {
    printf 'package: new\n' >slices/new.yaml
    apply_slices
    cmp slices/new.yaml release/slices/new.yaml
}

@test "patches a package" {
    write_patch
    apply_slices
    grep '^  libs:' release/slices/old.yaml
}

@test "reports every problem at once" {
    # apply the patch once so the second run hits an already-applied patch
    write_patch
    apply_slices
    printf 'package: old\n' >slices/old.yaml
    : >slices/notes.txt
    run -1 apply_slices
    grep '^old.yaml is in' <<<"${output}"
    grep '^old.patch does not apply' <<<"${output}"
    grep '^notes.txt is neither' <<<"${output}"
}

@test "fails without a slices dir" {
    rmdir slices
    run ! apply_slices
}

@test "makes symlinks relative if their target is in the root" {
    mkdir -p root/run root/var root/usr/bin
    : >root/usr/bin/gawk
    ln -s /run root/var/run
    ln -s /usr/bin/gawk root/usr/bin/awk
    ln -s /etc/localtime root/localtime
    "${BATS_TEST_DIRNAME}/bin/normalize" root
    [ "$(readlink root/var/run)" = ../run ]
    [ "$(readlink root/usr/bin/awk)" = gawk ]
    [ "$(readlink root/localtime)" = /etc/localtime ]
}

@test "drops suid and sgid bits" {
    mkdir root
    : >root/mount
    # macos only allows sgid for a group of your own
    chgrp "$(id -g)" root/mount
    chmod 6755 root/mount
    "${BATS_TEST_DIRNAME}/bin/normalize" root
    [ -x root/mount ]
    [ ! -u root/mount ]
    [ ! -g root/mount ]
}

@test "points python shebangs at env" {
    mkdir root
    printf '#!/usr/bin/python3\npass\n' >root/plain
    printf '#!/usr/bin/python3 -Es\nimport sys; print(sys.argv[1:], sys.flags.isolated)\n' >root/args
    printf '#!/bin/sh\n# python\n' >root/other
    chmod +x root/args
    "${BATS_TEST_DIRNAME}/bin/normalize" root
    [ "$(cat root/plain)" = $'#!/usr/bin/env python3\npass' ]
    [ "$(head -n 2 root/args)" = $'#!/bin/sh\n\'\'\'\'exec python3 -Es -- "$0" "$@" # \'\'\'' ]
    [ "$(root/args 'a b')" = "['a b'] 0" ]
    [ "$(cat root/other)" = $'#!/bin/sh\n# python' ]
}

@test "removes sitecustomize.py" {
    mkdir -p root/usr/lib/python3.14
    : >root/usr/lib/python3.14/sitecustomize.py
    : >root/usr/lib/python3.14/site.py
    "${BATS_TEST_DIRNAME}/bin/normalize" root
    [ "$(ls root/usr/lib/python3.14)" = site.py ]
}

# stands in for the real chisel, and prints its arguments
fake_chisel() {
    mkdir -p fake root/run
    printf '#!/bin/sh\necho "$@"\nln -s /run root/link\n' >fake/chisel
    chmod +x fake/chisel
    PATH="${PWD}/fake:${PATH}"
}

@test "cuts from the staged release and normalizes the root" {
    fake_chisel
    run -0 "${BATS_TEST_DIRNAME}/bin/chisel" cut --root root foo_bins
    [ "${output}" = "cut --release ${BATS_TEST_DIRNAME}/chisel-releases --ignore=unmaintained --ignore=unstable --root root foo_bins" ]
    [ "$(readlink root/link)" = run ]
}

@test "cuts for the arch and into the install dir of the part" {
    fake_chisel
    CRAFT_ARCH_BUILD_FOR=arm64 CRAFT_PART_INSTALL=root \
        run -0 "${BATS_TEST_DIRNAME}/bin/chisel" cut foo_bins
    [ "${output}" = "cut --release ${BATS_TEST_DIRNAME}/chisel-releases --ignore=unmaintained --ignore=unstable --arch arm64 --root root foo_bins" ]
    [ "$(readlink root/link)" = run ]
}

@test "normalizes the root it was given over the install dir" {
    fake_chisel
    mkdir -p part/run
    ln -s /run part/link
    CRAFT_PART_INSTALL=part run -0 "${BATS_TEST_DIRNAME}/bin/chisel" cut --root root foo_bins
    [ "$(readlink root/link)" = run ]
    [ "$(readlink part/link)" = /run ]
}

@test "passes other commands on to chisel" {
    fake_chisel
    run -0 "${BATS_TEST_DIRNAME}/bin/chisel" find --release x foo
    [ "${output}" = "find --release x foo" ]
}

@test "refuses to run from PATH" {
    fake_chisel
    PATH="${BATS_TEST_DIRNAME}/bin:${PATH}" run -1 chisel cut --root root foo_bins
}
