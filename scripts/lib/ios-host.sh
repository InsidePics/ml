# Shared by the iOS device scripts: generates test-apps/host/ios if needed,
# copies the fixtures into each pod (CocoaPods bundles nothing through a link
# or from outside a pod), has autolinking add the pods' test specs, installs.
# Source it from a script in scripts/; it leaves the shell in the host.
root="$(cd "$(dirname "$0")/.." && pwd)"
host="$root/test-apps/host"
# Pod name → its directory under packages/.
pods=(
  "ExpoAppleIntelligence:expo-apple-ml"
  "ExpoMlKit:expo-ml-kit"
  "ExpoImageMlTools:expo-image-ml-tools"
)

# CocoaPods bundles no resource from outside a pod or through a link: copy
# the fixtures into each pod's Tests/Fixtures (git-ignored) first.
for entry in "${pods[@]}"; do
  dir="${entry##*:}"
  rm -rf "$root/packages/$dir/ios/Tests/Fixtures"
  cp -R "$root/fixtures" "$root/packages/$dir/ios/Tests/Fixtures"
done

cd "$host"
# Every run, not only the first: it refreshes the native project in place,
# so a change to the config plugins (expo-ml-kit's `features`) reaches it.
CI=1 pnpm exec expo prebuild -p ios --no-install

# From prebuild's Podfile every run, so the edit never stacks. For XCTest
# (IOS_HOST_MODE=tests, the default), our pods leave autolinking and are
# declared again with their test specs (autolinking adds none, and its
# includeTests would pull in Expo's own). For the JS API app
# (IOS_HOST_MODE=app), plain autolinking, which registers every module.
[ -f ios/Podfile.prebuild ] || cp ios/Podfile ios/Podfile.prebuild
cp ios/Podfile.prebuild ios/Podfile
if [ "${IOS_HOST_MODE:-tests}" = tests ]; then
  excluded=""
  declared=""
  for entry in "${pods[@]}"; do
    pod="${entry%%:*}"
    dir="${entry##*:}"
    excluded+="\"$dir\", "
    declared+="  pod \"$pod\", :path => \"../../../packages/$dir/ios\", :testspecs => [\"${pod}Tests\"]\\
"
  done
  sed -i '' -E "s|^  use_expo_modules!.*$|  use_expo_modules!(exclude: [${excluded%, }])\\
${declared}|" ios/Podfile
fi
(cd ios && pod install)

# Built with the iOS 27 SDK, an app without the UIScene lifecycle does not
# launch, and CocoaPods' generated test host has none: give it one scene
# configuration (no scene delegate; the tests show no UI).
scene=":UIApplicationSceneManifest"
role="$scene:UISceneConfigurations:UIWindowSceneSessionRoleApplication"
for plist in ios/Pods/AppHost-*/AppHost-*-Info.plist; do
  /usr/libexec/PlistBuddy -c "Delete $scene" "$plist" 2>/dev/null || true
  /usr/libexec/PlistBuddy -c "Add $scene dict" \
    -c "Add $scene:UIApplicationSupportsMultipleScenes bool false" \
    -c "Add $scene:UISceneConfigurations dict" \
    -c "Add $role array" -c "Add $role:0 dict" \
    -c "Add $role:0:UISceneConfigurationName string Default" "$plist"
done
