# local-slices

lets a [rock](https://documentation.ubuntu.com/rockcraft/) use [chisel](https://github.com/canonical/chisel) slices which haven't landed in [chisel-releases](https://github.com/canonical/chisel-releases) yet. at build time, local-slices overlays them on a clone of chisel-releases.

> [!WARNING]
> this part is for developing slices easily and consistently in the rockcrafters org, with the intent of upstreaming them to chisel-releases. it ought *not* to be used for any production rock.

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
    source-tag: v0
    prime: [-local-slices]  # <- important

  hello:
    plugin: nil
    after: [local-slices]  # <- also important
    override-build: |
      "${CRAFT_STAGE}"/local-slices/bin/chisel cut \
        --arch "${CRAFT_ARCH_BUILD_FOR}" \
        --root "${CRAFT_PART_INSTALL}" \
        base-files_base hello_bins
```

- `source-tag` can be `v0` or `v0.1`, which move to the newest matching release, or a fixed one like `v0.1.0`.
- `prime` keeps the definitions and scripts out of the rock.
- `bin/chisel` runs the usual chisel. its `cut` uses `local-slices/chisel-releases` unless given another `--release`, and runs `bin/normalize` on the root afterwards. call it by its path, not through `PATH`.
- `bin/normalize <root>` follows what rockcraft does for `stage-slices`, so that the same slice cut either way doesn't clash. it makes absolute symlinks relative, drops suid and sgid bits, points python shebangs at `/usr/bin/env` and removes `sitecustomize.py`.

the build fails if a `.yaml` is now in chisel-releases or a `.patch` no longer applies, listing every failing file.

> [!NOTE]
> rockcraft doesn't notice changes in `slices/`. run `rockcraft clean local-slices` after editing `slices/`, or to get a newer chisel-releases.

## options

set with `make-parameters`, e.g. `make-parameters: [RELEASE=ubuntu-26.04]`:

- `SLICES` is the definitions dir, `${CRAFT_PROJECT_DIR}/slices` by default.
- `RELEASE` is the chisel-releases branch, by default the one for the build environment's ubuntu version.
