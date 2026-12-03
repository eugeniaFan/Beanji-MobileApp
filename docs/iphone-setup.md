# Beanji CI

I have no Mac, so a macOS CI runner builds and tests the app for me.

## CI run

The workflow `.github/workflows/ios-tests.yml` runs on every commit to `main` and manually
(Actions tab, "iOS tests", "Run workflow"). A newer run cancels an older one to save macOS minutes.
It uses no secrets and has read-only permissions. It runs `bash scripts/verify.sh`:
static checks first, then `xcodebuild test` on an available iPhone simulator without code signing.

After the tests, the workflow builds the app with `scripts/build-ipa.sh` and stores the result
as the artifact `Beanji.ipa` on the workflow run.

Locally (Linux or Windows with bash) only the static part works:
`bash scripts/verify.sh --static`. Without `xcodebuild` the full script stops with a clear error.
