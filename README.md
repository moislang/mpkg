# mpkg

Dependency resolution for Moi, written in Moi. The package has no compiler source,
filesystem or network dependency. The caller supplies catalog rows and direct
requirements. The caller also handles transport, integrity checks and lock storage.

## Usage

Import `mpkg.PackageCatalog` and create a `PackageCatalog()`. Call
`catalog.resolve(catalog.split(indexText, 10), "demo.lib ^1.0.0")`.
The result is the selected rows, each terminated by LF. An empty string means
no solution, invalid input or an empty request. Validate direct requirements
with `catalog.requirements(catalog.split(request, 32), 0)` for diagnostics.

Each row contains a package root, numeric version, comma-separated export names,
matching comma-separated lowercase SHA-256 digests and optional dependency pairs.
Supply at most one row per package and version. Omit withdrawn releases.
Only stable three-component versions with up to four digits per component are
supported. Exact and caret constraints select the newest compatible release,
backtracking on conflicts. Cycles and graphs exceeding 64 selected packages fail.

## Tests

Run from this checkout with a preview Moil compiler supporting byte conversion.

```sh
moil run Contracts.moi
moil build Contracts.moi --native -o ./contract-test
./contract-test
```

Both commands executing the tests exit with zero on success.
The compiler bootstrap uses a pinned copy with a package and import adapter.
Changes to resolution belong in this repository.
