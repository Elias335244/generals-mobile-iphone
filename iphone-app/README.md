# Generals Mobile iPhone — app sources (public)

Current payload: Generals Mobile iPhone V2.1 build 10638 (must
match `build-info.env`).

These files are read by the all-at-once self-source workflow
(`build-iphone-all-at-once-nored13.yml`, uploaded once to
`.github/workflows/` on the default branch). Changing their
contents needs no new workflow upload (renaming/removing the named
patches/documents, adding top-level entries, or touching
cache-key/blocked trees still does): push here, then run that
workflow fresh from the default branch in the Actions tab (never
Re-run an old run — a re-run rebuilds the old commit and misses
new sources). Named patch/document names must match case-exactly,
including on case-insensitive filesystems.

- `build-info.env` — `VERSION=` (visible version) and `BUILD=` (build
  number) written into the IPA. Bump `BUILD` every build AND update
  every `V<version> build <build>` stamp in all four
  `documents/*.txt` files, this README, and the log stamps in
  patches 001/002 to match; validation requires every stamp to
  equal `build-info.env` exactly (one updated stamp beside stale
  stamps is rejected).
- `overlay/` — files copied over the pinned upstream engine tree before
  Configure, same relative paths. May not touch `vcpkg.json`,
  `CMakePresets.json`, `cmake/triplets/`, or `.gitmodules`.
  Currently empty except `.gitkeep` (copied then removed by the
  workflow), on purpose: no upstream file is copied wholesale. Overlay also may not touch `vcpkg-configuration.json`,
  `.git/`, `.github/`, `.gitattributes`, `.gitignore`, `vcpkg/`,
  `build/`, `iphone-ci-logs/`, or `.vcpkg-cache/`, and may not
  overlay a source symlink (the copy would write through it).
  `.git`, `.github`, `.gitattributes` and `.gitignore` are blocked
  as any path component, not only at the top (so `sub/.github/`
  and `sub/.gitattributes` are also rejected). No filename in
  `iphone-app/` may contain a newline or carriage return.
- `patches/` — `*.patch` files applied with `git apply` in name order
  after the overlay, against pinned upstream
  `ammaarreshi/Generals-Mac-iOS-iPad@c5c8c4d3e757033d9ab464f6bd6e15e91e0e742f`.
  - `001-ios-first-run-and-scale-diagnostics.patch` — first-run
    missing-files checklist written to Documents, `Maps/` folder
    created, screen point/pixel/scale/usable-bounds logged. No layout
    or design change.
  - `002-ios-memory-diagnostics.patch` — low-memory event
    handling and periodic memory log. Touch-timing log is deferred
    (not in this build), so the filename says memory only. No
    touch behaviour change. (The old
    `002-ios-memory-and-touch-diagnostics.patch` name is stale:
    delete it when pushing this payload; validation rejects it,
    including a wrong-case-stem copy of that stale name.)
  Patches may not touch the same cache-key/blocked trees listed
  under `overlay/` above (including `.git`/`.github`/
  `.gitattributes`/`.gitignore` at any depth), may not create
  symlinks or gitlinks (exact file modes `100644`/`100755` only,
  no duplicate or combined new/deleted/old/new mode lines; a
  mode-change-only diff needs a differing old+new mode pair),
  and must be LF-only. A no-newline marker in a hunk must be
  exact and follow a `-`/`+` line.
  Patches must be canonical git-generated patches, stricter
  than `git apply` in places: unquoted space-free paths only,
  no blank separator lines, file ends with a newline, empty
  context is a single space, exact `diff --git`/`---`/`+++`
  headers matching any rename/copy paths, `/dev/null` sides
  consistent with new/deleted file mode (rename/copy never
  combined with either), exact `index`/similarity lines, and
  exact hunk headers/arithmetic/order with no all-context
  hunk. Validation rejects anything else early, naming the patch
  file and the reason, and the line where the parser can
  pinpoint it.
- `documents/` — files copied into the artifact's
  `iphone-documents-files/` folder, beside the IPA: first-run steps,
  the exact test checklist (interface sizes, touch, memory), credits,
  and `PARITY-READINESS.txt`.
- `app-icon.png.b64` — 1024x1024 iPhone app icon carried as
  base64 text (76-column lines), exact Android winged-shield
  emblem on graphite (same emblem as the phone and Telegram
  icon). It is text because Muse's GitHub connection pushes
  text only, not the PNG binary. Validation strictly decodes
  it early and requires exactly 139713 bytes with SHA-256
  `50d44bf14757505d5f7bf6ac06c5d176623d4856712ae986747805db38c147dc`
  and a 1024x1024 PNG header; both jobs then decode it again
  with the same checks and resize it into the app bundle. A
  raw `app-icon.png` here is rejected as an unexpected entry.
- `parity-config.json` — gate record only. The workflow checks it
  against a strict known schema at every depth: exact keys in
  every object (nested empty objects and deleted gates/flags are
  rejected), no duplicate JSON keys, `catalog_url` only null in
  its one known place, text only in its known places, every flag
  exactly false, memory numbers positive integers, `schema`
  exactly 1. Its values are not used to enable anything and it is
  not shipped beside the IPA.

Push this payload BEFORE uploading/running the workflow; validation
fails fast if it is missing. The workflow file itself goes to
`.github/workflows/` on the default branch, and the fresh Run is
dispatched from the default branch. Leave `run_simulator` OFF on
the proof run (OFF is the device IPA only; ON also runs the
unproven simulator evidence job); tap Run once, always a fresh
Run, never Re-run.

## Public warning

This repository is public. Everything pushed here is public forever.
No private Android patch stack, no cheat codes, no December/online
logic, and no game files belong here unless Elias explicitly decides
otherwise. The workflow rejects game/app/archive/binary files
(`.big`, `.apk`, `.ipa`, `.zip`, `.tar`, `.tgz`, `.7z`, `.rar`,
`.dylib`, `.a`, `.gz`, `.xz`, `.bz2`, `.tbz2`, `.zst`, `.dmg`,
`.pkg`, `.exe`, `.dll`, `.so`, `.o`, `.lib`, `.framework`, `.app`,
`.xcframework`), symlinks, hidden patches/documents (except
`.gitkeep`), and any file over 20 MB.

Engine code is GPLv3 (EA source release, community lineage credited in
`documents/CREDITS.txt`). Game assets are not included; bring your own
legally owned copy.
