#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'USAGE'
Usage: ossm/scripts/build-proxy-with-wee8.sh [--check]
Build //:envoy with the Linux x86_64/libstdc++ wee8 bundle.
--check verifies the Bazel link action and skips compilation.

WEE8_BUNDLE    Path to an extracted bundle (takes precedence over an image).
WEE8_IMAGE     Existing local or published producer image.
WEE8_PRODUCER  Producer checkout used to build a missing default local image
               (default: ~/V8-LIBRARY/proxy-wee8).
WEE8_OUT       Output and Bazel cache directory (default: ../build-wee8
               relative to the Proxy checkout).
USAGE
}

mode=build
case "$#:${1:-}" in
    0:) ;;
    1:--check) mode=check ;;
    1:--help|1:-h) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
esac
if [[ $(uname -sm) != "Linux x86_64" ]]; then
    echo 'The wee8 bundle requires a native Linux x86_64 host.' >&2
    exit 1
fi

proxy=$(cd "$(dirname "$0")/../.." && pwd -P)
builder=$(<"$proxy/ossm/ci/builder-image")
out=${WEE8_OUT:-"$proxy/../build-wee8"}
mkdir -p "$out"
out=$(cd "$out" && pwd -P)
# Serialize access to the Bazel server/cache and the published output.
exec 9<"$out"
flock 9

stage=$(mktemp -d "$out/.wee8.XXXXXXXX")
container=
cleanup() {
    if [[ -n "$container" ]]; then docker rm "$container" >/dev/null || true; fi
    rm -rf -- "$stage"
}
trap cleanup EXIT
if [[ -n ${WEE8_BUNDLE:-} ]]; then
    for dir in include lib src third_party; do
        cp -R --reflink=auto -- "$WEE8_BUNDLE/$dir" "$stage/"
    done
else
    image=${WEE8_IMAGE:-localhost/proxy-wee8:1.32}
    if [[ -z ${WEE8_IMAGE:-} ]] && ! docker image inspect "$image" >/dev/null 2>&1; then
        producer=${WEE8_PRODUCER:-"$HOME/V8-LIBRARY/proxy-wee8"}
        submodule=$(git -C "$producer" submodule status -- proxy)
        if [[ $submodule != " "* ]]; then
            git -C "$producer" submodule update --init -- proxy
        fi
        docker build --load --platform linux/amd64 --network=none \
            --build-arg "BUILDER_IMAGE=$builder" -t "$image" -f "$producer/Containerfile" "$producer"
    fi
    container=$(docker create --platform linux/amd64 "$image" /unused)
    docker cp "$container:/opt/ossm/wee8/." "$stage/"
fi
for member in lib/libwee8.a include/v8.h include/wasm.h src/wasm/c-api.h third_party/wasm-api/wasm.hh; do
    if [[ ! -s "$stage/$member" ]]; then
        echo "Incomplete wee8 bundle: missing or empty $member" >&2
        exit 1
    fi
done
cp "$proxy/ossm/wee8/wee8.BUILD" "$stage/BUILD.bazel"
touch "$stage/REPO.bazel"

# Pass the host revision explicitly so Git worktree checkouts also work.
revision=$(git -C "$proxy" rev-parse HEAD)
status=Clean
if ! git -C "$proxy" diff --quiet HEAD --; then status=Modified; fi
mkdir -p "$out/home"
docker run --rm --platform linux/amd64 --network=none \
    --user "$(id -u):$(id -g)" --security-opt label=disable \
    -e HOME=/out/home \
    -e "BUILD_SCM_REVISION=$revision" -e "BUILD_SCM_STATUS=$status" \
    -v "$proxy:/work:ro" -v "$stage:/opt/ossm/wee8:ro" -v "$out:/out" \
    -w /work --entrypoint /bin/bash "$builder" ossm/wee8/build-in-container.sh "$mode"
if [[ $mode == build ]]; then echo "Built $out/envoy"; fi
