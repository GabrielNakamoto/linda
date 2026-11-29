const std = @import("std");
const tensor = @import("tensor.zig");
const cudaz = @import("cudaz");
const cuda = cudaz.CAPI.cuda;
const runtime = @import("runtime.zig");


pub const CUDARuntime = struct {
  const Self = @This();
  device: cudaz.Device,

  pub fn init() !Self {
    return .{ .device = try cudaz.Device.default() };
  }

  pub fn deinit(self: Self) void {
    self.device.deinit();
  }

  pub fn exec(self: Self, gpa: std.mem.Allocator, kernel: runtime.KernelImage) ![]const u8 {
    // allocate buffers on device for every intermediate, input, and output Tensor
    // hmmm CudaSlice has to be comptime known?
    var buffers: std.ArrayList(cudaz.Cudaslice(T)) = .empty;
    var params: std.ArrayList(*anyopaque) = .empty;
    for (kernel.schedule.items) |node| {
      if (node.op == .Buffer) {
        // root nodes reside in zig allocated host memory with existing elements,
        // must be copied to device first
        const bytes = node.data orelse return error.EmptyBuffer;
        const hbuf: []const T = @alignCast(std.mem.bytesAsSlice(T, bytes));

        const dbuf = try self.device.htodCopy(T, hbuf);
        try buffers.append(gpa, dbuf);
      } else {
        const dbuf = try self.device.alloc(T, node.numel());
        try buffers.append(gpa, dbuf);
      }
    }

    defer for (buffers.items) |buf| buf.free();

    // these buffers will be passes as kernel params by ptr
    for (buffers.items) |*buf| try params.append(gpa, @ptrCast(@constCast(&buf.device_ptr)));

    const module = try cudaz.Device.loadPtxText(kernel.source);
    const kernel = try module.getFunc("linda_program_kernel");

    const res = cuda.cuLaunchKernel(
      kernel.cu_func, kernel.thread_dims[0], kernel.thread_dims[1], kernel.thread_dims[2],
      kernel.grid_dims[0], kernel.grid_dims[1], kernel.grid_dims[2], null, @ptrCast(params.items.ptr), null);

    if (res != cuda.CUDA_SUCCESS) return error.CudaLaunchFailed;

    // copy result tensor back to host
    const resultBuffer = try cudaz.Device.syncReclaim(T, gpa, buffers.items[buffers.items.len-1]);
    return resultBuffer.items;
  }
};
