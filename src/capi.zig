// NOTE: centralized import so duplicates don't get opaque struct errors
// between modules due to zig interop
// Zig 0.17 removed @cImport: `imports` is now the module generated from
// src/capi.h by the translate-c step in build.zig.
pub const imports = @import("capi_gen");
