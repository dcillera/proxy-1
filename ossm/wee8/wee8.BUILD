# From envoy_toolshed 0.5.26.envoy, v8/wee8_prebuilt.bzl (Linux x86_64).
load("@rules_cc//cc:defs.bzl", "cc_library")

package(default_visibility = ["//visibility:public"])

filegroup(
    name = "headers",
    srcs = glob(
        [
            "include/**",
            "third_party/**/*.h",
            "third_party/**/*.hh",
            "src/**/*.h",
        ],
    ),
)

filegroup(
    name = "libs",
    srcs = ["lib/libwee8.a"],
)

# The wasm C-API public headers are #included as "wasm-api/wasm.hh", mirroring
# the source @v8//:wee8 target's strip_include_prefix = "third_party" (scoped so
# it does not put the rest of third_party/ on the include path).
cc_library(
    name = "wasm_c_api_headers",
    hdrs = glob(
        [
            "third_party/wasm-api/*.h",
            "third_party/wasm-api/*.hh",
        ],
    ),
    strip_include_prefix = "third_party",
)

cc_library(
    name = "wee8",
    srcs = ["lib/libwee8.a"],
    hdrs = [":headers"],
    includes = [
        ".",
        "include",
    ],
    defines = [
        "GOOGLE3",
        "V8_ADVANCED_BIGINT_ALGORITHMS",
        "V8_CONCURRENT_MARKING",
        "V8_DEPRECATION_WARNINGS",
        "V8_ENABLE_CONTINUATION_PRESERVED_EMBEDDER_DATA",
        "V8_ENABLE_EXTENSIBLE_RO_SNAPSHOT",
        "V8_ENABLE_LAZY_SOURCE_POSITIONS",
        "V8_ENABLE_MAGLEV",
        "V8_ENABLE_SPARKPLUG",
        "V8_ENABLE_TURBOFAN",
        "V8_ENABLE_UNDEFINED_DOUBLE",
        "V8_ENABLE_WEBASSEMBLY",
        "V8_HAVE_TARGET_OS",
        "V8_IMMINENT_DEPRECATION_WARNINGS",
        "V8_TARGET_OS_LINUX",
        "V8_TLS_USED_IN_LIBRARY",
        "V8_TYPED_ARRAY_MAX_SIZE_IN_HEAP=64",
        "V8_TARGET_ARCH_X64",
    ],
    # System libraries v8_libbase links against (its own `linkopts`). The LLVM
    # toolchain adds these by default so they were never missed under libc++;
    # hermetic gcc on the base glibc 2.31 sysroot links only what is asked for
    # (platform-posix.cc needs dlsym from libdl there).
    linkopts = [
        "-ldl",
        "-lpthread",
        "-lrt",
    ],
    linkstatic = True,
    # abseil/icu are deliberately excluded from libwee8.a (consumers provide
    # their own), so the prebuilt must carry the same abseil LINK deps as the
    # source @v8//:wee8 target or libwee8.a's objects (cpp-heap, turboshaft
    # reducers, ...) are left with undefined absl::container_internal::* refs.
    # Keep in sync with the `deps` of `:noicu/v8` in V8's BUILD.bazel (as
    # patched in envoyproxy/bazel-registry). str_format is additionally needed
    # as a compile dep because proxy-wasm's v8.cc #includes it directly. Also
    # re-expose the wasm C-API headers so the prebuilt is a drop-in.
    deps = [
        ":wasm_c_api_headers",
        "@abseil-cpp//absl/container:btree",
        "@abseil-cpp//absl/container:flat_hash_map",
        "@abseil-cpp//absl/container:flat_hash_set",
        "@abseil-cpp//absl/hash",
        "@abseil-cpp//absl/strings",
        "@abseil-cpp//absl/strings:str_format",
    ],
)
