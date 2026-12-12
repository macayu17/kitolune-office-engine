# Kitolune Office engine

LibreOffice compiled to WebAssembly, headless, for converting Word, Excel and PowerPoint files to PDF
in the browser on [Kitolune](https://kitolune.com). Documents never leave the device.

This repository holds the exact recipe used to build the engine. The built files are attached to each
[release](../../releases), and Kitolune's build downloads them pinned by SHA-256.

## What is in the build

- **LibreOffice** `libreoffice-25.8.7.3` (commit `30742500f2d3eb4366ac312fa33d3dcabdb3eba5`), from
  <https://git.libreoffice.org/core> (mirror: <https://github.com/LibreOffice/core>), with the patches in
  [`patches/`](patches).
- **Emscripten** 3.1.46 via [emsdk](https://github.com/emscripten-core/emsdk).
- Configure options in [`autogen.input`](autogen.input): headless (`--disable-gui`), Writer, Calc and
  Impress, packaged for Emscripten.

It contains **no Qt** and no other GUI toolkit. The bundled third-party libraries are the ones LibreOffice
builds from its `external/` directory; libraries offered under several licences are used under their
permissive option (for example cairo, graphite, hunspell and liblangtag under the MPL 2.0, redland
under the Apache License 2.0).

## Licence

LibreOffice is licensed under the [Mozilla Public License 2.0](https://www.mozilla.org/MPL/2.0/); parts
derived from Apache OpenOffice are under the Apache License 2.0. The source code of the files in each
release is the LibreOffice commit above plus the patches in this repository. Each release also carries
that source, so it stays available even if an upstream server moves:

- `libreoffice-core-25.8.7.3-30742500.tar.gz`: the LibreOffice source tree at the pinned commit;
- `libreoffice-25.8.7.3-external-sources.tar`: every third-party source archive the build downloaded,
  listed with its SHA-256 and upstream URL in [`source-archives.json`](source-archives.json).

[`build-provenance.json`](build-provenance.json) records the toolchain commits, the recipe file hashes
and the size and SHA-256 of every built file. Third-party licences are
listed in `readlicense_oo/license/LICENSE.fodt` and `external/` of the LibreOffice source.

The recipe in this repository (`build.sh`, `autogen.input`, `patches/`) is available under the MPL 2.0.

## Rebuild

On Linux x86-64 with the tools listed at the top of [`build.sh`](build.sh):

```sh
./build.sh /path/to/an/empty/work/directory
```

The result is in `core/workdir/installation/LibreOffice/emscripten/`: `soffice.js`, `soffice.worker.js`,
`soffice.wasm`, `soffice.data` and `soffice.data.js.metadata`. Builds are not bit-for-bit reproducible
(timestamps and toolchain details can differ); the release notes list the SHA-256 of the published files.

## Patches

- `0001-expat-use-dev-urandom-on-emscripten.patch`: LibreOffice 25.8 compiles expat's Windows-only
  `rand_s` entropy source for Emscripten, which fails. This uses `/dev/urandom`, as on macOS. Upstream
  master fixed the same issue (it uses `getentropy` with a newer expat).
- `0002-basic-define-isVBAEnabled-without-scripting.patch`: with scripting disabled (as in this build),
  `SbiRuntime::isVBAEnabled()` is compiled out while the BASIC value code still calls it, so the final
  link fails. Without scripting no BASIC or VBA runs, so it returns `false`.
- `0003-more_fonts-add-noto-sans-devanagari.patch`: bundles Noto Sans Devanagari 2.007 (SIL Open Font
  License 1.1, from https://github.com/notofonts/devanagari) like LibreOffice's other Noto fonts, so
  Hindi and other Devanagari text renders. The font archive is in `source-archives.json`.
- `0004-more_fonts-add-noto-sans-thai-and-cjk.patch`: bundles Noto Sans Thai 2.002 and Noto Sans CJK
  2.004 Regular and Bold (both SIL Open Font License 1.1, from https://github.com/notofonts/thai and
  https://github.com/notofonts/noto-cjk), so Thai, Chinese, Japanese and Korean text renders. The
  font archives are in `source-archives.json`.
