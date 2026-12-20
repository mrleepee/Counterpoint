#!/bin/bash
# Exercise the release scripts in a temporary project. No real app launches,
# user Applications writes, or changes to the signed development build.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$(mktemp -d "$PWD/build/installer-test.XXXXXXXX")
trap 'rm -rf "$root"' EXIT
cp install.sh release.sh "$root/"
cd "$root"
export HOME="$root/home" PATH="$root/stubs:$PATH"
mkdir -p stubs "$HOME/Applications" build/Counterpoint.app/Contents/MacOS
cat >stubs/pgrep <<'EOF'
#!/bin/bash
exit "${MOCK_PROCESS_STATUS:-1}"
EOF
cat >stubs/open <<'EOF'
#!/bin/bash
[[ "$1" == -g && "$2" == "$HOME/Applications/Counterpoint.app" ]] || exit 2
touch "$HOME/launch"
EOF
printf '#!/bin/bash\nexit 0\n' >build.sh
chmod +x stubs/* build.sh
source_app=build/Counterpoint.app
target="$HOME/Applications/Counterpoint.app"
cp /usr/bin/true "$source_app/Contents/MacOS/Counterpoint"
plist="$source_app/Contents/Info.plist"
plutil -create xml1 "$plist"
plutil -insert CFBundleIdentifier -string local.counterpoint.dj "$plist"
plutil -insert CFBundleExecutable -string Counterpoint "$plist"
plutil -insert CFBundlePackageType -string APPL "$plist"
sign_version() {
    plutil -replace CFBundleShortVersionString -string "$1" "$plist"
    codesign --force --sign - "$source_app"
}
sign_version 0.13.0
./install.sh
[[ -e "$HOME/launch" && $(./install.sh --check) == 0.13.0 ]]
rm "$HOME/launch"
sign_version 0.15.1
for status in 0 3; do
    if MOCK_PROCESS_STATUS="$status" ./install.sh; then exit 1; fi
    [[ ! -e "$HOME/launch" && $(plutil -extract CFBundleShortVersionString raw "$target/Contents/Info.plist") == 0.13.0 ]]
done
cat >stubs/mv <<'EOF'
#!/bin/bash
if [[ "$1" == */.counterpoint.*/Counterpoint.app ]]; then exit 1; fi
exec /bin/mv "$@"
EOF
chmod +x stubs/mv
if ./install.sh; then exit 1; fi
[[ ! -e "$HOME/launch" && $(plutil -extract CFBundleShortVersionString raw "$target/Contents/Info.plist") == 0.13.0 ]]
rm stubs/mv
cat >stubs/mktemp <<'EOF'
#!/bin/bash
if [[ "$2" == "$HOME/Applications/"* ]]; then exit 1; fi
exec /usr/bin/mktemp "$@"
EOF
chmod +x stubs/mktemp
if ./release.sh; then exit 1; else [[ $? == 73 ]]; fi
[[ ! -e "$HOME/launch" && ! -e Applications && $(plutil -extract CFBundleShortVersionString raw "$target/Contents/Info.plist") == 0.13.0 ]]
rm stubs/mktemp
./release.sh
[[ -e "$HOME/launch" && $(./install.sh --check) == 0.15.1 ]]
echo "PASS fresh install, active and unknown session guards, rollback, blocked destination and upgrade"
