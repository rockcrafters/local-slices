# local-slices

lets a [rock](https://documentation.ubuntu.com/rockcraft/) use [chisel](https://github.com/canonical/chisel) slices which are still in development. the definitions live in the rock's own repo until they land in [chisel-releases](https://github.com/canonical/chisel-releases), and this puts them on top of it when the rock is built.

## use

put the definitions in `slices/`, next to `rockcraft.yaml`:

- `<package>.yaml` for a package which chisel-releases doesn't have.
- `<package>.patch` for a change to one it does, as `git diff` prints it in a checkout of chisel-releases.

then add the part, and cut from what it stages:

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

- `prime` keeps the definitions themselves out of the rock.
- `stage-slices` can't see local slices, since rockcraft always cuts those from the real chisel-releases. it's fine for parts which don't need any.
- rockcraft makes absolute symlinks relative for `stage-slices`, but not for a `chisel cut` of your own. two parts with the same link can clash over that.

## when the build fails

it fails if a `.yaml` is in chisel-releases by now, or if a `.patch` doesn't apply any more. that usually means the slices have landed, so drop the local copy. all such files are listed in one go.

rockcraft doesn't notice changes in `slices/`. after one, or to get a newer chisel-releases, run `rockcraft clean local-slices`.

## options

set these with `make-parameters`, e.g. `make-parameters: [RELEASE=ubuntu-26.04]`:

- `SLICES` is the dir with the definitions, `${CRAFT_PROJECT_DIR}/slices` by default.
- `RELEASE` is the branch of chisel-releases, by default the one for the ubuntu version of the build environment.
- `REPO` is where to clone it from.

## development

`make verify` runs shellcheck and the tests. `make help` lists the rest.
