#!/bin/sh

#  ci_post_xcodebuild.sh
#  BeatRate
#
#  Created by Tomasz Wojtyniak on 01/06/2025.
#
#  Uploads the archive's dSYMs to Crashlytics. The Crashlytics build phase
#  uploads in the background, and Xcode Cloud tears the machine down when the
#  build ends — so on Xcode Cloud that upload never finishes. This one runs in
#  the foreground. A failed upload is logged but doesn't fail the build.

# The PR test workflow also runs ./test: the logic packages on macOS, the architecture and
# Release guards, and the CLI behavior journeys. Its exit code is this script's, so a failure
# fails the required "PR Unit Tests" check. It runs after build-for-testing, the only phase
# with the repository: test-without-building gets ci_scripts alone (exit 126, no ./test).
if [ "$CI_WORKFLOW" = "PR Unit Tests" ] && [ "$CI_XCODEBUILD_ACTION" = "build-for-testing" ]; then
  command -v node >/dev/null || HOMEBREW_NO_AUTO_UPDATE=1 brew install node || exit 1
  exec "$CI_PRIMARY_REPOSITORY_PATH/test"
fi

# Only archive actions produce dSYMs worth uploading.
[ -n "$CI_ARCHIVE_PATH" ] || exit 0

case "$CI_XCODE_SCHEME" in
  "BeatRate Development") ENVIRONMENT=Development ;;
  *) ENVIRONMENT=Production ;;
esac

"$CI_DERIVED_DATA_PATH/SourcePackages/checkouts/firebase-ios-sdk/Crashlytics/upload-symbols" \
  -gsp "$CI_PRIMARY_REPOSITORY_PATH/App/$ENVIRONMENT/GoogleService-Info.plist" \
  -p ios \
  "$CI_ARCHIVE_PATH/dSYMs" \
  || echo "error: Crashlytics dSYM upload failed for $CI_XCODE_SCHEME"
