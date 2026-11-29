const std = @import("std");
const runtime = @import("runtime.zig");
const tensor = @import("../tensor.zig");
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
    _ = gpa;
    for (kernel.schedule, 0..) |node, i| {
      const length = node.numel() * @sizeOf(tensor.dtypeToZig(node.dtype));
      const code = lmrb.lmrb_runtime_add_buffer(self.handle, @intCast(length));
      if (code != 0) return error.MetalBufferAllocationFailed;

      if (node.op == .Buffer)
        if (lmrb.lmrb_runtime_fill_buffer(self.handle, kernel.schedule.len-1, sink.data) != 0)
          return error.FailedToFillMetalBuffer;
    }

    // should block until outputs have been realized
    lmrb.lmrb_runtime_launch_kernel(self.handle, kernel.source,
      kernel.thread_dims[0], kernel.thread_dims[1], kernel.thread_dims[2],
      kernel.grid_dims[0], kernel.grid_dims[1], kernel.grid_dims[2]);

    const data = lmrb.lmrb_runtime_get_buffer(self.handle, kernel.schedule.len-1);
    lmrb.lmrb_runtime_clear_buffers(self.handle);

    // where should result buffers be allocated on host?
    // probably the persistent arena

    return @ptrCast(data);
  }
};
