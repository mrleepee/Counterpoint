#!/bin/bash
# Publish a tested, committed local release. Do not silently include working changes.
set -euo pipefail
cd "$(dirname "$0")"
[[ $(git branch --show-current) == main && -z $(git status --porcelain) ]] || {
    echo "Commit release changes on main before publishing." >&2
    exit 1
}
app=build/Counterpoint.app
codesign --verify --deep --strict "$app"
cmp Info.plist "$app/Contents/Info.plist"
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
tag="v$version"
head=$(git rev-parse HEAD)
if git show-ref --verify --quiet "refs/tags/$tag"; then
    [[ $(git rev-parse "$tag^{commit}") == "$head" ]] || {
        echo "$tag already identifies another commit." >&2
        exit 1
    }
else
    git tag -a "$tag" -m "Counterpoint $version" "$head"
fi
git push --atomic origin refs/heads/main "refs/tags/$tag"
remote=$(git ls-remote origin refs/heads/main "refs/tags/$tag^{}")
for ref in refs/heads/main "refs/tags/$tag^{}"; do
    grep -Fxq "$head"$'\t'"$ref" <<<"$remote" || { echo "Could not verify $ref" >&2; exit 1; }
done
echo "Verified origin/main and $tag at $head"
