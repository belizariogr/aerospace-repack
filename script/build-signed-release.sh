#!/usr/bin/env bash
# Builds the release with ./build-release.sh, then re-signs it with a Developer ID Application certificate
# (hardened runtime + secure timestamp), notarizes it with Apple and staples the ticket to the app.
# The result can be installed on another Mac without removing the quarantine attribute.
#
# Usage:
#   ./script/build-signed-release.sh --build-version 0.21.3-Repack.2 \
#       [--codesign-identity "Developer ID Application: Name (TEAMID)"]
#
# The identity and the notarization credentials are taken from .env (see .env.example) or from the environment:
#   MACOS_CODESIGN_IDENTITY
#   MACOS_NOTARY_APPLE_ID + MACOS_NOTARY_PASSWORD (app-specific password) + MACOS_TEAM_ID
#   or AEROSPACE_NOTARY_PROFILE  keychain profile created with `xcrun notarytool store-credentials`
#
# .github/workflows/release.yml runs this script when a release tag is pushed.
cd "$(dirname "$0")/.."
source ./script/setup.sh
if test -f .env; then source ./.env; fi

build_version=''
codesign_identity="${MACOS_CODESIGN_IDENTITY:-}"
while test $# -gt 0; do
    case $1 in
        --build-version) build_version="$2"; shift 2;;
        --codesign-identity) codesign_identity="$2"; shift 2;;
        *) echo "Unknown option $1" > /dev/stderr; exit 1;;
    esac
done

if test -z "$build_version"; then echo "--build-version is mandatory" > /dev/stderr; exit 1; fi
if test -z "$codesign_identity"; then echo "--codesign-identity is mandatory" > /dev/stderr; exit 1; fi
if ! grep -q '^Developer ID Application: ' <<< "$codesign_identity"; then
    echo "Notarization requires a 'Developer ID Application: ...' identity" > /dev/stderr
    exit 1
fi

if test -n "${AEROSPACE_NOTARY_PROFILE:-}"; then
    notary_args=(--keychain-profile "$AEROSPACE_NOTARY_PROFILE")
elif test -n "${MACOS_NOTARY_APPLE_ID:-}" && test -n "${MACOS_NOTARY_PASSWORD:-}" && test -n "${MACOS_TEAM_ID:-}"; then
    notary_args=(--apple-id "$MACOS_NOTARY_APPLE_ID" --password "$MACOS_NOTARY_PASSWORD" --team-id "$MACOS_TEAM_ID")
else
    echo "Set AEROSPACE_NOTARY_PROFILE, or MACOS_NOTARY_APPLE_ID, MACOS_NOTARY_PASSWORD and MACOS_TEAM_ID" > /dev/stderr
    exit 1
fi

# Fail before the long build if the credentials don't work
/usr/bin/xcrun notarytool history "${notary_args[@]}" > /dev/null

./build-release.sh --build-version "$build_version" --codesign-identity "$codesign_identity"

dist_name="AeroSpace-v$build_version"
dist=".release/$dist_name"
app="$dist/AeroSpace.app"
cli="$dist/bin/aerospace"

sign() {
    /usr/bin/codesign --force --timestamp --options runtime --sign "$codesign_identity" "$@"
}

# Inside out: nested code first, then the bundle
sign "$app/Contents/Frameworks/libswiftCompatibilitySpan.dylib"
sign --entitlements ./resources/AeroSpace.entitlements "$app"
sign "$cli"

/usr/bin/codesign --verify --deep --strict --verbose=2 "$app"
/usr/bin/codesign --verify --strict --verbose=2 "$cli"

zip_path="$PWD/.release/$dist_name.zip"
rm -f "$zip_path"
(cd .release && /usr/bin/ditto -c -k --keepParent "$dist_name" "$zip_path")

/usr/bin/xcrun notarytool submit "$zip_path" "${notary_args[@]}" --wait --timeout 30m --output-format json \
    > ".release/notary-result.json"
cat ".release/notary-result.json"
if ! grep -q '"status" *: *"Accepted"' ".release/notary-result.json"; then
    submission_id=$(plutil -extract id raw ".release/notary-result.json" 2> /dev/null || true)
    if test -n "$submission_id"; then
        /usr/bin/xcrun notarytool log "$submission_id" "${notary_args[@]}" ".release/notary-log.json" || true
    fi
    echo "Notarization was not accepted. See .release/notary-log.json" > /dev/stderr
    exit 1
fi

# Bare Mach-O binaries can't hold a stapled ticket; Gatekeeper fetches the CLI's ticket online
staple() {
    local status=0
    /usr/bin/xcrun stapler staple "$app" || status=$?
    if test "$status" = 0; then
        /usr/bin/xcrun stapler validate "$app"
        return
    fi
    # GitHub runners lose the connection to api.apple-cloudkit.com (stapler exits with 68), and retries don't help.
    # rcodesign fetches the same ticket without CFNetwork. spctl below checks the result
    if test "$status" != 68 || test "${GITHUB_ACTIONS:-}" != true; then return "$status"; fi
    echo "stapler can't reach CloudKit. Stapling with rcodesign"
    local name=apple-codesign-0.22.0-macos-universal
    /usr/bin/curl -fsSL --retry 3 -o ".release/$name.tar.gz" \
        "https://github.com/indygreg/apple-platform-rs/releases/download/apple-codesign%2F0.22.0/$name.tar.gz"
    echo "7031ee75ca2a55c558071701078517c05d959e012dd87833ac6b4a23c5ff52b9  .release/$name.tar.gz" | /usr/bin/shasum -a 256 -c -
    /usr/bin/tar -xzf ".release/$name.tar.gz" -C .release
    ".release/$name/rcodesign" staple "$app"
}
staple
test -f "$app/Contents/CodeResources" # The stapled ticket
/usr/sbin/spctl --assess --type execute --verbose=4 "$app"

# Re-pack so the zip contains the stapled app
rm -f "$zip_path"
(cd .release && /usr/bin/ditto -c -k --keepParent "$dist_name" "$zip_path")

echo
echo "$zip_path"
