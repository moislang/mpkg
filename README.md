# mpkg

The preview package manager and project driver for Moi. Moil can compile a
prepared project offline without mpkg. Use a matching Moil distribution
that includes the standard library, checked process capture and file helpers.
The original resolver-only revision of mpkg predates these commands.

## Build and test

From this checkout with Moil on PATH, run `make test`. Set `MOIL` to
an absolute executable path to select a specific compiler. For a development
compiler outside a distribution, set `MOIL_LIBRARY_ROOT` to the absolute
path of the matching library tree. The tests use temporary registries and
a simulated HTTP transport. No server credentials are needed.

On native POSIX hosts with a supported Moil linker, run the following.

```sh
make test-native
make install PREFIX="$HOME/.local"
mpkg --help
mpkg new my-demo
cd my-demo
mpkg build --release
mpkg run
```

For the Windows VM, build the client once and use the PowerShell driver.
Keep the image beside the script. The driver supplies directory creation
and launches Moil with the arguments planned by the Moi client.
A packaged `moil.ps1` also supplies test discovery when available.

```powershell
moil build Main.moi -o mpkg.mlbc
$mpkg = (Resolve-Path ./mpkg.ps1).Path
& $mpkg new my-demo
Set-Location my-demo
& $mpkg check
& $mpkg metadata --format-version 1
& $mpkg run
```

The image also accepts `moil /path/to/mpkg.mlbc run <command> ...`.
On VMs without a process provider use `init` in an existing directory and
`--plan` for compiler commands. The Windows driver handles those host limits.

## Projects and workspaces

`init [name]` creates `mpkg.yaml`, a compiler properties file and `Main.moi` in the current
directory. `new <name>` first creates a directory. Both refuse to overwrite
an existing project. Hyphens in the name become underscores in the root
package.

The project manifest uses a restricted YAML 1.2 mapping.

```yaml
formatVersion: 1
name: "demo-app"
version: "0.1.0"
rootPackage: "demo_app"
sourceDir: "."
dependencies:
  demo.math: "^1.0.0"
```

The version 1 reader accepts these keys plus `libraryPaths`. It requires
`formatVersion` and `rootPackage`. Values use portable ASCII names and paths,
with optional single or double quotes. Full-line comments are supported.
Only `dependencies` supports nesting. Indent each package by two spaces.
Aliases, escapes, duplicate keys and unknown keys are rejected.
`mpkg add demo.math` selects the highest active release and saves its caret
requirement. Supply an exact version as the second argument to pin it.
The YAML mapping generates `mod.deps` for the compiler. When migrating an
existing project, keep its declarations identical or use `mpkg add`.
With no mapping, legacy projects keep their own `mod.deps`.
Project commands refresh the generated `moislang.properties` for Moil.
Edit the YAML and run `mpkg check` before using Moil directly. Projects with
only a hand-written properties file still work. The adapter refuses to
replace a file that lacks its generation marker.

`check`, `build` and `run` select `Main.moi` in the configured `source.dir`.
`test` selects that directory. Pass compiler or application arguments after
`--`, for example `mpkg test -- --report json`, `mpkg run -- "two words"`
or `mpkg build -- --wasm -o app.wasm`. `build --release` selects
`--opt speed`. The compiler owns the target checks and exit codes.
`--plan` prepares dependencies and prints ordered argument vectors as YAML
without launching the compiler. The native launcher sets `MOIL` from PATH
unless an executable was specified.

An optional `mpkg.workspace` lists one project directory per line, relative
to the workspace. Use `.` to include the current directory. Entries use
slash separators, with no absolute paths or parent traversal. Each member
has a unique `root.package`, its own manifest, lock and cache. Commands
visit members in file order. Select one with `--package <root.package>`
for `run` or when forwarding extra arguments. Each invocation compiles a
source closure. There is no shared binary artifact cache.

`metadata --format-version 1` returns a YAML mapping with `formatVersion`
and `members`. Each member lists its identity, version, manifest, local
library paths, main target if present, direct requirements and locked
packages. Each locked package lists export names, SHA-256 values and
dependency edges. Use `--locked --offline` for a read-only check.

## Publish and consume two files locally

Set `MOIL_REGISTRY` to an existing absolute directory. Use separate
directories for the publisher and consumer. In the publisher directory
create `Answer.moi` and `Extra.moi` as follows.

```moi
package demo.math
public class Answer { public constructor() {} public method value(): int { return 40 } }
```

```moi
package demo.math
public class Extra { public constructor() {} public method value(): int { return 2 } }
```

Publish with `mpkg publish demo.math 1.0.0 Answer.moi Extra.moi`.
The publisher checks the first nonblank line after leading `//` comments
for a matching `package` declaration. It reads direct dependencies from
the project YAML or legacy `mod.deps`. In a YAML project `mpkg publish`
exports its entry file using rootPackage and version. Use
`mpkg publish --manifest Answer.moi Extra.moi` for explicit files.
Use `mpkg search math` to list matching active releases. In a different,
empty directory run `mpkg init example` and `mpkg add demo.math '^1.0.0'`.
Replace the generated main file with this consumer.

```moi
package example
import demo.math.Answer
import demo.math.Extra
func main(): int { return Answer().value() + Extra().value() }
```

`mpkg fetch --locked --offline` checks the populated cache.
`moil run Main.moi` returns 42. Commit `mpkg.yaml` and `mod.lock` (legacy projects also need `mod.deps`) and ignore
`.moil-*.moipkg`. After checkout, `mpkg fetch --locked` restores missing
sources. `--locked` forbids lock creation. `--offline` requires a prepared
lock and cache for declared dependencies. Stale locks require an explicit
`mpkg update`. A withdrawn release stays available to locked consumers.
`mpkg withdraw demo.math 1.0.0` excludes it from future resolutions.
Publishing a second copy of any version fails.

## Formats and provider limits

The registry stores an `index` and immutable content-addressed blobs.
Active index rows and LF-terminated lock rows hold a root, numeric version,
comma-separated export names, matching lowercase SHA-256 digests and optional
dependency pairs. An index row with a leading `! ` is withdrawn.
Exact and caret requirements select the newest compatible stable
three-component version, with up to four digits per component. Resolution
backtracks on transitive conflicts. It rejects cycles, more than 64 roots
or more than 64 exports per row. Each root has one version. The lock
validator checks first-discovery order, reachability and every constraint.
It performs no version search.

Use a single writer with the bootstrap VM. Native hosts with the matching
runtime support a process-scoped registry lock and file replacement.
Public reads default to the Moi development bucket. Override
`MOIL_REGISTRY` with an HTTPS root or local directory. The Windows and
Linux SDK adapters use curl to fetch only requested files. The raw VM
uses local directories. Publishing always needs an explicit destination.
Remote writes need native process capture and a compatible
`/usr/bin/curl`. Configure an HTTPS registry and `MOIL_REGISTRY_TOKEN`
for authenticated POST operations. For signed PUT, set
`MOIL_BKTREGISTRY_ENDPOINT` to the same HTTPS root and provide the
corresponding access key ID and secret key through
`MOIL_BKTREGISTRY_ACCESS_KEY_ID` and `MOIL_BKTREGISTRY_SECRET_ACCESS_KEY`.
The provider expects conditional writes and an ETag on an existing index.
Only a missing object (404) permits creation. Requests have a 30-second
timeout and a 2 MiB transfer limit. Network publication is preview and
requires independent deployment testing. No package scripts are executed.

## Shared compiler contract

Keep version selection within the marked region of `PackageCatalog.moi`.
[Moil](https://github.com/moislang/moil) adapts the remaining catalog checks,
`PackageDigest.moi` and `PackageLock.moi` for its offline bootstrap.
Run `make mpkg-compare MPKG_REPO="$MPKG_REPO"` in Moil to compare a
reviewed mpkg checkout with its pinned snapshot.
