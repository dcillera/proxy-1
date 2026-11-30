#!/usr/bin/env bash
# Invoked by ossm/scripts/build-proxy-with-wee8.sh inside the Maistra builder.
set -euo pipefail

# Bazel creates bazel-external in the vendor directory. Give it a writable
# directory whose entries point at the vendored sources in the read-only checkout.
vendor=/tmp/wee8-vendor
mkdir "$vendor"
find /work/ossm/vendor -mindepth 1 -maxdepth 1 ! -name bazel-external \
    -exec ln -s -t "$vendor" -- {} +

repo=envoy_toolshed++wee8_prebuilt_extension+wee8_prebuilt_x86_64_libstdcxx
bazel=(bazel --output_user_root=/out/bazel)
flags=(--config=release --config=x86_64 --lockfile_mode=off --repository_disable_download
       --symlink_prefix=/ "--vendor_dir=$vendor" --define=ossm_prebuilt_wee8=1
       "--override_repository=$repo=/opt/ossm/wee8")

# Bazel returns success for an empty query. Require a matching final link.
"${bazel[@]}" aquery "${flags[@]}" --output=text --noinclude_commandline \
    'inputs(".*/lib/libwee8[.]a$", mnemonic("CppLink", //:envoy))' > /out/wee8-link-actions.txt
if ! grep -Fq "$repo/lib/libwee8.a" /out/wee8-link-actions.txt; then
    echo 'The //:envoy link action does not include the local wee8 archive.' >&2
    exit 1
fi
echo 'Verified that //:envoy links the prebuilt libwee8.a.'
if [[ $1 == check ]]; then exit 0; fi

"${bazel[@]}" build "${flags[@]}" //:envoy
bin=$("${bazel[@]}" info "${flags[@]}" bazel-bin)
"$bin/envoy" --version
# Publish the verified binary on the same filesystem with an atomic rename.
tmp=$(mktemp /out/.envoy.XXXXXXXX)
trap 'rm -f -- "$tmp"' EXIT
install -m 0755 "$bin/envoy" "$tmp"
mv -fT "$tmp" /out/envoy
