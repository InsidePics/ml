# Contributing

`AGENTS.md` holds the rules: 300-line files, dependencies through `pnpm add`
only, one path per behaviour, feature branch and PR.

## Developing

```sh
pnpm install
pnpm gate                                  # lint, format, types, TS, Kotlin (JVM), Swift (macOS)
pnpm test:device:ios <udid> <team>         # every package's XCTests on an iPhone
pnpm test:android [serial]                 # every package's instrumented tests on an emulator
pnpm test:api:ios <udid> <team>            # the JS API through Expo's bridge, on an iPhone
pnpm test:api:android                      # the same on Android
```

The emulator needs `hw.gps=no` and software rendering; see the header of
`scripts/test-android.sh`.

A full, clean, passing device run posts its result to GitHub as the commit
status `device/ios` or `device/android`. For a run made before the commit was
pushed, push and run `bash scripts/report-device-results.sh <ios|android> <sha>`.

## Fixtures

The native tests share `fixtures/`; each file's source, author and licence
are in [`fixtures/FIXTURES.md`](fixtures/FIXTURES.md). Expected results are
JSON beside them and change only through the `--record` mode of the test
scripts, reviewed in the PR diff.

## Releasing

Packages are published to npm by GitHub Actions, never from a laptop:

1. Bump the package's `version` in a PR and merge it to `main`.
2. Only if the release changes `expo-ml-kit`'s or `expo-apple-ml`'s iOS code
   since that package's previous tag: run `pnpm test:device:ios` on that
   `main` commit (it posts `device/ios`). Nothing in the cloud runs ML Kit or
   Apple's models on an iPhone.
3. Tag the commit `<package directory>@<version>` and push the tag:

   ```sh
   git tag expo-ml-kit@0.2.0 <sha> && git push origin expo-ml-kit@0.2.0
   ```

`.github/workflows/publish.yml` then checks that the tag matches the version
and the commit is on `main` (`scripts/release-check.sh`). If the release
changes the package's Android code, it runs the Android suites on an emulator
in GitHub Actions; if it changes ML Kit or Apple iOS code, it requires the
iPhone run. Then it runs the gate (Swift tests on macOS included), builds the
package and publishes it. npm trusts the workflow (trusted publishing), so
there is no token, and every version carries provenance: a signed link to the
commit that built it.

**A new package** must exist on npm before npm can trust the workflow for it,
so its first version is the one manual publish, by a maintainer, from a clean
`main`:

```sh
cd packages/<package> && CI=1 pnpm build && npm publish
```

Then, on npmjs.com, the package's Settings → Trusted Publisher: GitHub
Actions, repository `InsidePics/ml`, workflow `publish.yml`.
