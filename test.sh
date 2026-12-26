#!/bin/sh -e
# shellcheck shell=dash
# usage: ./test.sh. needs git and make, but no network

here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "${tmp:?}"' EXIT
failed=0

run() {
    status=0
    "$@" >"${tmp}/out" 2>&1 || status=$?
}

ok() {
    printf 'ok    %s\n' "$1"
}

not_ok() {
    printf 'FAIL  %s\n' "$1"
    sed 's/^/      /' "${tmp}/out"
    failed=1
}

says() {
    grep -qF "$1" "${tmp}/out"
}

# what chisel-releases would look like
git init -q -b ubuntu-26.04 "${tmp}/upstream"
mkdir "${tmp}/upstream/slices"
printf 'format: v3\n' >"${tmp}/upstream/chisel.yaml"
printf 'package: old\nslices:\n  bins:\n' >"${tmp}/upstream/slices/old.yaml"
(
    cd "${tmp}/upstream"
    git add chisel.yaml slices/old.yaml
    git -c user.name=test -c user.email=test@localhost commit -q --no-gpg-sign -m 'test: a release'
)

mkdir -p "${tmp}/rock/slices" "${tmp}/bad" "${tmp}/empty"
printf 'package: new\n' >"${tmp}/rock/slices/new.yaml"
cat >"${tmp}/rock/slices/old.patch" <<'P'
--- a/slices/old.yaml
+++ b/slices/old.yaml
@@ -1,3 +1,4 @@
 package: old
 slices:
   bins:
+  libs:
P
printf 'package: old\n' >"${tmp}/bad/old.yaml"
sed 's/^ package: old/ package: older/' "${tmp}/rock/slices/old.patch" >"${tmp}/bad/old.patch"
: >"${tmp}/bad/notes.txt"

name='adds and patches packages'
git clone -q "${tmp}/upstream" "${tmp}/clone"
run "${here}/apply-slices" "${tmp}/rock/slices" "${tmp}/clone"
if [ "${status}" -eq 0 ] \
    && cmp -s "${tmp}/rock/slices/new.yaml" "${tmp}/clone/slices/new.yaml" \
    && grep -q '^  libs:' "${tmp}/clone/slices/old.yaml"; then
    ok "${name}"
else
    not_ok "${name}"
fi

name='fails once upstream has them'
run "${here}/apply-slices" "${tmp}/rock/slices" "${tmp}/clone"
if [ "${status}" -eq 1 ] \
    && says 'new.yaml is in chisel-releases' \
    && says 'old.patch does not apply'; then
    ok "${name}"
else
    not_ok "${name}"
fi

name='reports every problem at once'
git clone -q "${tmp}/upstream" "${tmp}/clone-bad"
run "${here}/apply-slices" "${tmp}/bad" "${tmp}/clone-bad"
if [ "${status}" -eq 1 ] \
    && says 'old.yaml is in chisel-releases' \
    && says 'old.patch does not apply' \
    && says 'notes.txt is neither' \
    && says "can't use 3 of"; then
    ok "${name}"
else
    not_ok "${name}"
fi

name='takes an empty slices dir'
run "${here}/apply-slices" "${tmp}/empty" "${tmp}/clone"
if [ "${status}" -eq 0 ]; then ok "${name}"; else not_ok "${name}"; fi

name='wants a slices dir'
run "${here}/apply-slices" "${tmp}/missing" "${tmp}/clone"
if [ "${status}" -eq 1 ] && says "there is no ${tmp}/missing"; then ok "${name}"; else not_ok "${name}"; fi

name='wants a clone'
mkdir "${tmp}/no-clone"
cp -R "${tmp}/upstream/chisel.yaml" "${tmp}/upstream/slices" "${tmp}/no-clone/"
run "${here}/apply-slices" "${tmp}/rock/slices" "${tmp}/no-clone"
if [ "${status}" -eq 1 ] && says 'is not a clone'; then ok "${name}"; else not_ok "${name}"; fi

# as the make plugin does it, in a copy of the source
mkdir "${tmp}/build"
cp "${here}/apply-slices" "${here}/makefile" "${tmp}/build/"
unset SLICES DESTDIR MAKEFLAGS MFLAGS
export CRAFT_PROJECT_DIR="${tmp}/rock" RELEASE=ubuntu-26.04 REPO="${tmp}/upstream"
cd "${tmp}/build"

name='make fails if a slice does, also the second time'
run make -j2 SLICES="${tmp}/bad"
first="${status}"
run make -j2 SLICES="${tmp}/bad"
if [ "${first}" -ne 0 ] && [ "${status}" -ne 0 ] \
    && says "can't use 3 of" \
    && [ ! -e chisel-releases ]; then
    ok "${name}"
else
    not_ok "${name}"
fi

name='make, and then make install without another clone'
run make -j2
first="${status}"
run make -j2 install DESTDIR="${tmp}/install"
if [ "${first}" -eq 0 ] && [ "${status}" -eq 0 ] \
    && ! says 'git clone' \
    && [ -f "${tmp}/install/chisel-releases/chisel.yaml" ] \
    && [ -f "${tmp}/install/chisel-releases/slices/new.yaml" ] \
    && [ ! -e "${tmp}/install/chisel-releases/.git" ]; then
    ok "${name}"
else
    not_ok "${name}"
fi

exit "${failed}"
