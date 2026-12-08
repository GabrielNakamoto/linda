// Hand-written bindings for the Swift Metal runtime bridge (lmrb -> liblmrb.dylib).
// The Swift side uses @c (official @_cdecl, SE-0495), so these are plain C ABI
// symbols; no @cImport of the generated ObjC header is needed.
// NOTE: like capi.zig, keep these in a single shared module: every `opaque {}`
// declaration is a distinct type in Zig and duplicate externs must match exactly.
pub const Runtime = opaque {};

// Swift `Int` is ptrdiff_t, hence isize on our side.
pub extern fn lmrb_runtime_create() ?*Runtime;
pub extern fn lmrb_runtime_destroy(runtime: ?*Runtime) void;
pub extern fn lmrb_runtime_add_buffer(runtime: ?*Runtime, size: isize) isize;
pub extern fn lmrb_runtime_fill_buffer(runtime: ?*Runtime, idx: isize, src: *const anyopaque) isize;
pub extern fn lmrb_runtime_launch_kernel(runtime: ?*Runtime, source: [*c]const u8,
  lidx: isize, lidy: isize, lidz: isize, gidx: isize, gidy: isize, gidz: isize) isize;
pub extern fn lmrb_runtime_clear_buffers(runtime: ?*Runtime) void;
pub extern fn lmrb_runtime_get_buffer(runtime: ?*Runtime, idx: isize) *anyopaque;
