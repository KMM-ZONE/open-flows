#!/usr/bin/env bash
# Tests the semver_cmp function embedded in actions/check-version, actions/create-release and actions/new-version-notice:
#   1. all copies must be identical
#   2. SemVer 2.0.0 precedence rules (https://semver.org/#spec-item-11)
set -euo pipefail
cd "$(dirname "$0")/.."
export LC_ALL=C

extract() { sed -n '/# >>> semver_cmp/,/# <<< semver_cmp/p' "$1" | sed -E 's/^[[:space:]]+//'; }
A=$(extract actions/check-version/action.yml)
B=$(extract actions/create-release/action.yml)
C=$(extract actions/new-version-notice/action.yml)
if [ -z "$A" ] || [ "$A" != "$B" ] || [ "$A" != "$C" ]; then
  echo "❌ semver_cmp differs between actions/check-version, actions/create-release and actions/new-version-notice (or is missing)"
  diff <(echo "$A") <(echo "$B") || true
  diff <(echo "$A") <(echo "$C") || true
  exit 1
fi
eval "$A"

FAILED=0
check() { # a b expected
  local got inv
  got=$(semver_cmp "$1" "$2")
  case "$3" in 1) inv=-1 ;; -1) inv=1 ;; *) inv=0 ;; esac
  if [ "$got" != "$3" ] || [ "$(semver_cmp "$2" "$1")" != "$inv" ]; then
    echo "❌ semver_cmp $1 $2 -> $got (expected $3)"; FAILED=1
  fi
}

check 1.0.0 1.0.0 0
check 1.0.1 1.0.0 1
check 1.10.0 1.9.0 1          # numeric, not lexical
check 2.0.0 1.99.99 1
check 0.9.0 1.0.0 -1
check 1.0.0-alpha 1.0.0 -1    # a release outranks its pre-releases
check 1.0.0-alpha 1.0.0-alpha.1 -1
check 1.0.0-alpha.1 1.0.0-alpha.beta -1
check 1.0.0-alpha.beta 1.0.0-beta -1
check 1.0.0-beta 1.0.0-beta.2 -1
check 1.0.0-beta.2 1.0.0-beta.11 -1
check 1.0.0-beta.11 1.0.0-rc.1 -1
check 1.0.0-rc.1 1.0.0 -1
check 1.0.0-2 1.0.0-10 -1     # numeric identifiers compare as numbers
check 1.0.0-a 1.0.0-2 1       # alphanumeric outranks numeric
check 1.0.0-A 1.0.0-a -1      # ASCII order
check 1.0.0+build.5 1.0.0+build.9 0   # build metadata is ignored
check 1.0.0-rc.1+x 1.0.0-rc.1 0

if [ "$FAILED" = 0 ]; then echo "✅ semver_cmp: all checks passed (all three copies identical)"; fi

# ---------------------------------------------------------------------------------------------
# read_version: the version-file reader embedded in actions/check-version and actions/create-release
# ---------------------------------------------------------------------------------------------
extract_rv() { sed -n '/# >>> read_version/,/# <<< read_version/p' "$1" | sed -E 's/^[[:space:]]+//'; }
RA=$(extract_rv actions/check-version/action.yml)
RB=$(extract_rv actions/create-release/action.yml)
if [ -z "$RA" ] || [ "$RA" != "$RB" ]; then
  echo "❌ read_version differs between actions/check-version and actions/create-release (or is missing)"
  diff <(echo "$RA") <(echo "$RB") || true
  exit 1
fi
eval "$RA"

extract_resolver() { sed -n '/# >>> resolve_version_file/,/# <<< resolve_version_file/p' "$1" | sed -E 's/^[[:space:]]+//'; }
RFA=$(extract_resolver actions/check-version/action.yml)
RFB=$(extract_resolver actions/create-release/action.yml)
if [ -z "$RFA" ] || [ "$RFA" != "$RFB" ]; then
  echo "❌ resolve_version_file differs between actions/check-version and actions/create-release (or is missing)"
  exit 1
fi
eval "$RFA"
export SEMVER_RE='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$'

TMPD=$(mktemp -d); trap 'rm -rf "$TMPD"' EXIT
rv_check() { # label file expected
  local got; got=$(read_version "$2")
  if [ "$got" != "$3" ]; then echo "❌ read_version $1 -> '$got' (expected '$3')"; FAILED=1; fi
}
printf '1.2.3\n' > "$TMPD/VERSION";                       rv_check "plain" "$TMPD/VERSION" "1.2.3"
printf '  2.0.0-rc.1 \r\n\r\n' > "$TMPD/crlf.txt";          rv_check "plain with CRLF/space" "$TMPD/crlf.txt" "2.0.0-rc.1"
printf 'name: tflite_core\nversion: 0.12.6+3 # build\ndependencies:\n  foo:\n    version: ^9.9.9\n' > "$TMPD/pubspec.yaml"
rv_check "pubspec (build number, comment, nested version ignored)" "$TMPD/pubspec.yaml" "0.12.6+3"
printf 'name: x\nversion: "1.0.0"\n' > "$TMPD/pubspec.yml";   rv_check "pubspec.yml (quoted)" "$TMPD/pubspec.yml" "1.0.0"
mkdir -p "$TMPD/q"; printf "name: x\nversion: '4.5.6'\r\n" > "$TMPD/q/pubspec.yaml"
rv_check "pubspec (single quotes, CRLF)" "$TMPD/q/pubspec.yaml" "4.5.6"
printf '[project]\nname = "x"\nversion = "2.3.4"\n' > "$TMPD/pyproject.toml"
rv_check "pyproject.toml static project version" "$TMPD/pyproject.toml" "2.3.4"
printf '[tool.poetry]\nname = "x"\nversion = "5.6.7"\n' > "$TMPD/pyproject.toml"
rv_check "pyproject.toml Poetry version" "$TMPD/pyproject.toml" "5.6.7"
printf '[package]\nname = "x"\nversion = "1.4.0"\n' > "$TMPD/Cargo.toml"
rv_check "Cargo.toml package version" "$TMPD/Cargo.toml" "1.4.0"
printf '{"name":"x","version":"2.3.0"}\n' > "$TMPD/composer.json"
rv_check "composer.json" "$TMPD/composer.json" "2.3.0"
printf '{"VersionName":"3.4.0"}\n' > "$TMPD/plugin.uplugin"
rv_check "Unreal plugin manifest" "$TMPD/plugin.uplugin" "3.4.0"
printf '<Project><PropertyGroup><VersionPrefix>4.5.0</VersionPrefix></PropertyGroup></Project>\n' > "$TMPD/app.csproj"
rv_check "Dotnet project XML" "$TMPD/app.csproj" "4.5.0"
printf '<project xmlns="http://maven.apache.org/POM/4.0.0"><version>5.6.0</version></project>\n' > "$TMPD/pom.xml"
rv_check "Maven POM XML" "$TMPD/pom.xml" "5.6.0"
printf 'version=6.7.0\n' > "$TMPD/gradle.properties"
rv_check "Gradle properties" "$TMPD/gradle.properties" "6.7.0"
printf 'version = "7.8.0"\n' > "$TMPD/build.gradle.kts"
rv_check "Gradle Kotlin DSL" "$TMPD/build.gradle.kts" "7.8.0"
printf '[metadata]\nname = x\nversion = 8.9.0\n' > "$TMPD/setup.cfg"
rv_check "setuptools setup.cfg" "$TMPD/setup.cfg" "8.9.0"
printf 'from setuptools import setup\nsetup(name="x", version="1.2.2")\n' > "$TMPD/setup.py"
rv_check "setuptools setup.py" "$TMPD/setup.py" "1.2.2"
cat > "$TMPD/test.gemspec" <<'GEMSPEC'
Gem::Specification.new do |spec|
  spec.name = "reader-test"
  spec.version = "9.1.0"
end
GEMSPEC
rv_check "Ruby gemspec" "$TMPD/test.gemspec" "9.1.0"
printf "Pod::Spec.new do |s|\n  s.version = '1.2.1'\nend\n" > "$TMPD/test.podspec"
rv_check "CocoaPods podspec" "$TMPD/test.podspec" "1.2.1"
printf '<?php\n/*\n * Plugin Name: Test\n * Version: 2.3.1\n */\n' > "$TMPD/plugin.php"
rv_check "WordPress plugin header" "$TMPD/plugin.php" "2.3.1"
printf '{\n  "name": "x",\n  "version": "3.0.0-beta.2",\n  "dependencies": { "version": "^1.0.0" }\n}\n' > "$TMPD/package.json"
rv_check "package.json (pretty)" "$TMPD/package.json" "3.0.0-beta.2"
mkdir -p "$TMPD/c"; printf '{"name":"x","version":"7.1.0"}' > "$TMPD/c/package.json"
rv_check "package.json (compact)" "$TMPD/c/package.json" "7.1.0"
# the same package.json cases without node on PATH (sed fallback)
mkdir -p "$TMPD/bin"; for t in sed head tr cat; do ln -sf "$(command -v $t)" "$TMPD/bin/$t"; done
OLDPATH="$PATH"; PATH="$TMPD/bin"
rv_check "package.json (pretty, sed fallback)" "$TMPD/package.json" "3.0.0-beta.2"
rv_check "package.json (compact, sed fallback)" "$TMPD/c/package.json" "7.1.0"
PATH="$OLDPATH"

mkdir -p "$TMPD/auto"
(
  cd "$TMPD/auto"
  printf '[project]\nname = "auto-test"\nversion = "1.2.3"\n' > pyproject.toml
  printf '{"name":"docs","version":"9.9.9"}\n' > package.json
  if [ "$(resolve_version_file auto)" = "pyproject.toml" ]; then
    echo "  ✔ auto selects the first valid root manifest"
  else
    echo "  ✘ auto did not select the expected package manifest"; exit 1
  fi
)
mkdir -p "$TMPD/auto-version-only"
(
  cd "$TMPD/auto-version-only"
  printf '1.2.3\n' > VERSION
  if resolve_version_file auto > /dev/null 2>&1; then
    echo "  ✘ auto unexpectedly selected VERSION"; exit 1
  else
    echo "  ✔ auto does not select VERSION"
  fi
)

if [ "$FAILED" = 0 ]; then echo "✅ read_version: all checks passed (both copies identical, node and sed paths)"; fi
exit "$FAILED"
