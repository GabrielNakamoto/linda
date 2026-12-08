const std = @import("std");
const runtime = @import("runtime.zig");
const lmrb = @import("../lmrb.zig");

pub const MetalRuntime = struct {
  const Self = @This();
  handle: *lmrb.Runtime,

  pub fn deinit(self: Self) void {
    lmrb.lmrb_runtime_destroy(self.handle);
  }

  pub fn init() !Self {
    return .{
      .handle = lmrb.lmrb_runtime_create() orelse return error.MetalRuntimeInitFailed,
    };
  }

  pub fn exec(self: Self, gpa: std.mem.Allocator, kernel: runtime.KernelImage) ![]const u8 {
    const last = kernel.schedule.items.len-1;
    for (kernel.schedule.items) |node| {
      const length = node.numel() * node.dtype.sizeOf();
      const code = lmrb.lmrb_runtime_add_buffer(self.handle, @intCast(length));
      if (code != 0) return error.MetalBufferAllocationFailed;

      if (node.op == .Buffer)
        if (lmrb.lmrb_runtime_fill_buffer(self.handle, @intCast(last), @ptrCast(node.data)) != 0)
          return error.FailedToFillMetalBuffer;
    }

    // should block until outputs have been realized
    const launchCode = lmrb.lmrb_runtime_launch_kernel(
      self.handle, @ptrCast(kernel.source),
      kernel.thread_dims[0], kernel.thread_dims[1], kernel.thread_dims[2],
      kernel.grid_dims[0], kernel.grid_dims[1], kernel.grid_dims[2]
    );
    if (launchCode != 0) return error.MetalKernelLaunchFailed;

    const data = lmrb.lmrb_runtime_get_buffer(self.handle, @intCast(last));
    const sink = kernel.schedule.items[last];
    const ptr: [*]const u8 = @ptrCast(data);
    const len = sink.numel() * sink.dtype.sizeOf();
    const result =  try gpa.dupe(u8, ptr[0..len]);
    lmrb.lmrb_runtime_clear_buffers(self.handle);

    return result;
  }
};
