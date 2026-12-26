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
