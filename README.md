# local-slices

lets a [rock](https://documentation.ubuntu.com/rockcraft/) use [chisel](https://github.com/canonical/chisel) slices which haven't landed in [chisel-releases](https://github.com/canonical/chisel-releases) yet. at build time, local-slices overlays them on a clone of chisel-releases.

put slice files in `slices/`, next to `rockcraft.yaml`:

- `<package>.yaml` for a package chisel-releases doesn't have.
- `<package>.patch` for a change to an existing package, as a `git diff` from a chisel-releases checkout.

add the part and cut from what it stages:

```yaml
parts:
  local-slices:
    plugin: make
    source: https://github.com/rockcrafters/local-slices.git
    source-type: git
    source-tag: r1
    prime: [-chisel-releases]

  hello:
    plugin: nil
    after: [local-slices]
    override-build: |
      chisel cut --release "${CRAFT_STAGE}/chisel-releases" \
        --arch "${CRAFT_ARCH_BUILD_FOR}" --root "${CRAFT_PART_INSTALL}" \
        base-files_base hello_bins
```

- `prime` keeps the definitions out of the rock.
- `stage-slices` can't see local slices, so use it only for parts which don't need any.
- rockcraft makes absolute symlinks relative for `stage-slices` but not for your own `chisel cut`, so two parts with the same link can clash.

the build fails if a `.yaml` is now in chisel-releases or a `.patch` no longer applies, listing every failing file. that usually means the slices have landed, so drop the local copy.

rockcraft doesn't notice changes in `slices/`. run `rockcraft clean local-slices` after editing `slices/`, or to get a newer chisel-releases.

## options

set with `make-parameters`, e.g. `make-parameters: [RELEASE=ubuntu-26.04]`:

- `SLICES` is the definitions dir, `${CRAFT_PROJECT_DIR}/slices` by default.
- `RELEASE` is the chisel-releases branch, by default the one for the build environment's ubuntu version.
