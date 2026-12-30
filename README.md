# Generals Mobile — iPhone

iPhone version of Generals Mobile, same design and features as Android.
Work in progress. Nothing here is a finished or installable app yet.

## Step 2: unsigned compile proof

The workflow in `.github/workflows/build-iphone-unsigned.yml` compiles the
pinned public iOS engine source
(`ammaarreshi/Generals-Mac-iOS-iPad` at
`c5c8c4d3e757033d9ab464f6bd6e15e91e0e742f`, GPL v3 engine code, no game
assets) on a GitHub macOS runner, with code signing off.

- Manual start only: Actions → "iPhone unsigned compile proof" →
  Run workflow → target `device`. Pushing never starts a build.
- No Apple ID, no secrets, no game files are used.
- The result is an unsigned binary plus logs. It cannot install on an
  iPhone yet; signing and packaging are a later step.
- Players will supply their own legally owned game files, same as the
  Android launcher. No game assets are in this repo.

## Credits

Engine lineage: Westwood / EA Pacific and EA's GPL v3 source release,
TheSuperHackers, Fighter19, fbraz3 (GeneralsX), ammaarreshi (iOS port),
feliwir (FFmpeg/OpenAL work), plus DXVK, MoltenVK, SDL, OpenAL Soft,
FFmpeg and Liberation Fonts. Generals Mobile: Elias (Lead Developer),
Pioneers Fadi Labib, Reda Fayez, MYSOREZ, and GeneralsOnline.
EA has not endorsed and does not support this product. Command & Conquer
is a trademark of Electronic Arts Inc.
