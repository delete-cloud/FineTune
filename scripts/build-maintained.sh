#!/bin/bash
# Build on Apple silicon without access to publishing credentials.
set -euo pipefail
work=${RUNNER_TEMP:?}/finetune
mkdir -p "$work/test-host" "$work/artifact"
version=${1:?marketing version}
build=${2:?build number}
common=(-scheme FineTune -destination 'platform=macOS,arch=arm64'
  -clonedSourcePackagesDirPath "$work/packages" -onlyUsePackageVersionsFromResolvedFile
  CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= ONLY_ACTIVE_ARCH=YES)
xcodebuild -resolvePackageDependencies "${common[@]}" -derivedDataPath "$work/ReleaseDD"

# Tests run with a quiet host to avoid invoking the real audio engine or TCC.
for item in FineTune FineTuneTests FineTune.xcodeproj fineTuneIcon.icon; do
  ditto "$item" "$work/test-host/$item"
done
(
  cd "$work/test-host"
  cat > FineTune/FineTuneApp.swift <<'SWIFT'
import SwiftUI
@main struct FineTuneApp: App {
    var body: some Scene { Settings { EmptyView() } }
}
SWIFT
  xcodebuild "${common[@]}" -configuration Debug -derivedDataPath "$work/TestDD" \
    -parallel-testing-enabled NO -only-testing:FineTuneTests/ForkUpdatePolicyTests \
    -only-testing:FineTuneTests/InputReconnectTests \
    -only-testing:FineTuneTests/AudioEngineTapInitialStateTests \
    -only-testing:FineTuneTests/AudioEngineToggleMuteTests \
    -only-testing:FineTuneTests/VolumeControlTierCodableTests \
    -only-testing:FineTuneTests/DeviceVolumeOverrideTests \
    -only-testing:FineTuneTests/MockDeviceVolumeProvidingContractTests \
    -only-testing:FineTuneTests/DeviceVolumeOverrideMuteSyncTests \
    -only-testing:FineTuneTests/SettingsMigrationV10toV11Tests \
    -only-testing:FineTuneTests/SettingsManagerDeviceVolumeTierOverrideRoundTrip \
    -only-testing:FineTuneTests/DeviceVolumeStoredVolumeTests test
)
xcodebuild "${common[@]}" -configuration Release -derivedDataPath "$work/ReleaseDD" \
  MARKETING_VERSION="$version" CURRENT_PROJECT_VERSION="$build" build
app="$work/ReleaseDD/Build/Products/Release/FineTune.app"
info="$app/Contents/Info.plist"
test "$(plutil -extract CFBundleVersion raw "$info")" = "$build"
test "$(plutil -extract CFBundleShortVersionString raw "$info")" = "$version"
test "$(plutil -extract CFBundleIdentifier raw "$info")" = com.finetuneapp.FineTune

# Ad hoc hosts cannot validate the embedded Sparkle framework by team ID.
cp FineTune/FineTune.entitlements "$work/release.plist"
/usr/libexec/PlistBuddy -c 'Add :com.apple.security.cs.disable-library-validation bool true' "$work/release.plist"
codesign --force --sign - --options runtime --entitlements "$work/release.plist" "$app"
codesign --verify --deep --strict "$app"
ditto -c -k --keepParent "$app" "$work/artifact/FineTune-$build.zip"
