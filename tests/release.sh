#!/usr/bin/env bash
# Build the release files and install from them with the online installer,
# end to end, using file:// URLs (no network). Skips when zip/curl are missing.

set -euo pipefail

repo_root="$(cd -P -- "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

fail() {
  echo "release test: $*" >&2
  exit 1
}

# Always: the VERSION file must have a matching CHANGELOG section.
version="$(tr -d '[:space:]' < "$repo_root/VERSION")"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "VERSION file is not X.Y.Z: '$version'"
grep -q "^## ${version} " "$repo_root/docs/v1.0/CHANGELOG.md" || fail "CHANGELOG has no '## ${version} ...' section"

for tool in zip unzip curl tar; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "release test: skipped ($tool not installed)"
    exit 0
  fi
done

tmp="$(mktemp -d)"
cleanup() {
  rm -rf "$tmp"
}
trap cleanup EXIT

# Outside a git checkout (e.g. the test containers), give release.sh a
# stand-in commit, as CI's GITHUB_SHA would.
commit="$(git -C "$repo_root" rev-parse --verify -q HEAD 2>/dev/null || true)"
if [[ -z "$commit" ]]; then
  commit="0123456789abcdef0123456789abcdef01234567"
  export GITHUB_SHA="$commit"
fi

dist="$tmp/dist"
bash "$repo_root/scripts/release.sh" "v$version" "$dist" >/dev/null

name="shellmate-$version"
for f in "$name.tar.gz" "$name.zip" shellmate-install.sh SHA256SUMS RELEASE_NOTES.md; do
  [[ -s "$dist/$f" ]] || fail "missing release file: $f"
done
(cd "$dist" && if command -v sha256sum >/dev/null 2>&1; then sha256sum -c SHA256SUMS; else shasum -a 256 -c SHA256SUMS; fi) >/dev/null \
  || fail "SHA256SUMS does not match the files"

# Archives hold the runtime, not dev-only files.
listing="$(tar -tzf "$dist/$name.tar.gz")"
for f in .bash_profile VERSION profile.d/motd.sh scripts/install.sh; do
  [[ "$listing" == *"$name/$f"* ]] || fail "tarball is missing $f"
done
for f in profile.d/local.sh scripts/docker-test.sh tests/; do
  [[ "$listing" != *"$name/$f"* ]] || fail "tarball should not contain $f"
done

# What downstream packagers rely on (docs/v2.0/compatibility_contract.md):
# one top-level shellmate-X.Y.Z/ directory, plain files and directories only,
# and these files.
while IFS= read -r entry; do
  [[ "$entry" == "$name" || "$entry" == "$name/"* ]] || fail "tarball entry outside $name/: $entry"
done <<< "$listing"
while IFS= read -r line; do
  case "$line" in
    -*|d*) ;;
    *) fail "tarball has something other than a plain file or directory: $line" ;;
  esac
done < <(tar -tvzf "$dist/$name.tar.gz")
for f in .bash_profile VERSION CHANGELOG.md LICENSE COMMIT dependencies.tsv profile.d/10-common.sh; do
  [[ "$listing" == *"$name/$f"* ]] || fail "tarball is missing $f"
done
unpacked="$tmp/unpacked"
mkdir -p "$unpacked"
tar -xzf "$dist/$name.tar.gz" -C "$unpacked"
[[ "$(cat "$unpacked/$name/VERSION")" == "$version" ]] || fail "tarball VERSION is not $version"
[[ "$(cat "$unpacked/$name/COMMIT")" == "$commit" ]] || fail "tarball COMMIT is not $commit"
grep -qF "$commit" "$dist/RELEASE_NOTES.md" || fail "release notes do not name commit $commit"
awk -F'\t' '!/^#/ && NF != 5 { bad = 1; print "dependencies.tsv line " NR ": " $0 > "/dev/stderr" } END { exit bad }' \
  "$unpacked/$name/dependencies.tsv" || fail "dependencies.tsv rows must have 5 tab-separated columns"
(cd "$dist" && awk '{print $2}' SHA256SUMS | grep -qx "$name.tar.gz") || fail "SHA256SUMS has no plain '$name.tar.gz' entry"
# Capture first: piping into `grep -q` lets unzip die of SIGPIPE, which
# pipefail turns into a false "missing".
zip_listing="$(unzip -l "$dist/$name.zip")" || fail "could not list $name.zip"
[[ "$zip_listing" == *"$name/profile.d/motd.sh"* ]] || fail "zip is missing profile.d/motd.sh"

# Online installer, end to end, into a throwaway HOME.
home="$tmp/home"
mkdir -p "$home"
HOME="$home" SHELLMATE_VERSION="v$version" SHELLMATE_DOWNLOAD_BASE="file://$dist" \
  bash "$dist/shellmate-install.sh" --yes </dev/null >/dev/null \
  || fail "online installer failed"
[[ -L "$home/.bash_profile" ]] || fail "online installer did not link ~/.bash_profile"
[[ "$(cat "$home/.shellmate/VERSION")" == "$version" ]] || fail "installed VERSION is wrong"
doctor="$(HOME="$home" bash --noprofile --norc -c 'source "$HOME/.bash_profile"; shellmate_doctor')"
[[ "$doctor" == *"shellmate_version=$version"* ]] || fail "doctor does not report shellmate_version=$version"

# A tampered download must be refused.
printf 'tampered' >> "$dist/$name.tar.gz"
if HOME="$home" SHELLMATE_VERSION="v$version" SHELLMATE_DOWNLOAD_BASE="file://$dist" \
  bash "$dist/shellmate-install.sh" --yes </dev/null >/dev/null 2>&1; then
  fail "online installer accepted a tarball with the wrong checksum"
fi

echo "release test: ok ($name)"
