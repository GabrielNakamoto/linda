const std = @import("std");
const tensor = @import("../tensor.zig");
const backend = @import("../backend.zig");
const metal = @import("metal.zig");
// const nv = @import("nv.zig");

pub const KernelImage = struct {
  source: []const u8,
  thread_dims: []const u32,
  grid_dims: []const u32,
  schedule: std.ArrayList(*const tensor.Node)
};

// interface design pattern
// https://github.com/clarkezone/ziglings/blob/main/exercises/092_interfaces.zig
pub const Runtime = union(enum) {
  metal: metal.MetalRuntime,
  // cuda: nv.CUDARuntime,

  pub fn fromArch(arch: backend.Arch) !@This() {
    return switch (arch) {
      .METAL => .{ .metal = try metal.MetalRuntime.init() },
      else => return error.ArchRuntimeNotImplemented
      // .NV => .{ .cuda = try .init() }
    };
  }

  pub fn deinit(self: Runtime) void {
    switch (self) {
      inline else => |case| case.deinit()
    }
  }

  // arch agnostic interface, arena gpa shares lifetime with compilation and execution
  // returns host allocated buffer with output Tensor data
  pub fn exec(self: Runtime, gpa: std.mem.Allocator, kernel: KernelImage) ![]const u8 {
    switch (self) {
      inline else => |case| return try case.exec(gpa, kernel)
    }
  }
};
