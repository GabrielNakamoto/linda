import Foundation
import Metal

// (1) startup
// (2) kernel launch
// (3) kernel sync? just block for now until we have result, SharedEvents
private final class Runtime {
  let device: any MTLDevice
  let queue: any MTL4CommandQueue
  let allocator: any MTL4CommandAllocator
  let compiler: any MTL4Compiler
  var buffers: Array<MTLBuffer>
  var signal: UInt64

  init() throws {
    guard let device = MTLCreateSystemDefaultDevice(),
          let queue = device.makeMTL4CommandQueue(),
          let allocator = device.makeCommandAllocator()
    else {
      throw RuntimeError.initializationFailed;
    }

    self.signal = 1;
    self.compiler = try device.makeCompiler(descriptor: MTL4CompilerDescriptor());
    self.device = device;
    self.queue = queue;
    self.allocator = allocator;
    self.buffers = [];
  }
}

private enum RuntimeError: Error {
  case initializationFailed
}

// how to return error? cant use throws, error code?
@c(lmrb_runtime_launch_kernel)
public func runtime_launch_kernel(_ pointer: UnsafeMutableRawPointer?, _ source: UnsafePointer<Int8>,
  lidx: Int, lidy: Int, lidz: Int, gidx: Int, gidy: Int, gidz: Int
) -> Int {
  guard let pointer else { return -1; }
  let runtime = Unmanaged<Runtime>.fromOpaque(pointer).takeUnretainedValue();

  let threadDims = MTLSize(width: lidx, height: lidy, depth: lidz);
  let gridDims = MTLSize(width: gidx, height: gidy, depth: gidz);

  print("Launching metal kernel from swift runtime...");

  do {
    guard let done = runtime.device.makeSharedEvent() else {
      return -1;
    };

    let sourceString = String(cString: source);
    let lib = try runtime.device.makeLibrary(source: sourceString, options: MTLCompileOptions());

    let tableDescriptor = MTL4ArgumentTableDescriptor();
    tableDescriptor.label = "bindings";
    tableDescriptor.maxBufferBindCount = runtime.buffers.count;

    let bindings = try runtime.device.makeArgumentTable(descriptor: tableDescriptor);
    let funcDescr = MTL4LibraryFunctionDescriptor();
    funcDescr.library = lib;
    funcDescr.name = "linda_program_kernel";

    let pipeDescr = MTL4ComputePipelineDescriptor();
    pipeDescr.computeFunctionDescriptor = funcDescr;
    pipeDescr.label = "linda pipeline";

    let pipeline = try runtime.compiler.makeComputePipelineState(descriptor: pipeDescr);

    for (i, buf) in runtime.buffers.enumerated() {
      bindings.setAddress(buf.gpuAddress, index: i);
    }

    guard let commandBuffer = runtime.device.makeCommandBuffer() else {
      return -1;
    };

    commandBuffer.beginCommandBuffer(allocator: runtime.allocator);
    guard let computeEncoder = commandBuffer.makeComputeCommandEncoder() else {
      return -1;
    }

    let residencyDescr = MTLResidencySetDescriptor();
    residencyDescr.initialCapacity = runtime.buffers.count;
    let residency = try runtime.device.makeResidencySet(descriptor: residencyDescr);
    for buf in runtime.buffers {
      residency.addAllocation(buf);
    }
    residency.commit();

    computeEncoder.setComputePipelineState(pipeline);
    computeEncoder.setArgumentTable(bindings);


    computeEncoder.dispatchThreadgroups(threadgroupsPerGrid: gridDims, threadsPerThreadgroup: threadDims);

    computeEncoder.endEncoding();
    commandBuffer.endCommandBuffer();
    // TODO: how to batch together command buffers? more efficient pipelining
    runtime.queue.commit([commandBuffer]);
    runtime.queue.signalEvent(done, value: runtime.signal);

    // TODO: async dispatch? for now just block thread
    done.wait(untilSignaledValue: runtime.signal, timeoutMS: UInt64.max);

    runtime.signal += 1;
  } catch { return -1; }

  return 0;
}

// TODO: could just write these as class methods and then unwrap the instance ptr + invoke
@c(lmrb_runtime_get_buffer)
public func runtime_get_buffer(_ pointer: UnsafeMutableRawPointer?, _ idx: Int) -> UnsafeMutableRawPointer? {
  guard let pointer else { return nil; }
  let runtime = Unmanaged<Runtime>.fromOpaque(pointer).takeUnretainedValue();
  return runtime.buffers[idx].contents();
}

// TODO: buffers should try to be reused as much as possible, ring buffer??
@c(lmrb_runtime_clear_buffers)
public func runtime_clear_buffers(_ pointer: UnsafeMutableRawPointer?) -> Int {
  guard let pointer else { return -1; }
  let runtime = Unmanaged<Runtime>.fromOpaque(pointer).takeUnretainedValue();
  runtime.buffers.removeAll();
  return 0;
}

@c(lmrb_runtime_fill_buffer)
public func runtime_fill_buffer(_ pointer: UnsafeMutableRawPointer?, idx: Int, _ src: UnsafeRawPointer) -> Int {
  guard let pointer else { return -1; }
  let runtime = Unmanaged<Runtime>.fromOpaque(pointer).takeUnretainedValue();
  if (idx >= runtime.buffers.count) {
    return -1;
  }
  let buf = runtime.buffers[idx];
  memcpy(buf.contents(), src, buf.length);
  return 0;
}

@c(lmrb_runtime_add_buffer)
public func runtime_add_buffer(_ pointer: UnsafeMutableRawPointer?, _ size: Int) -> Int {
  guard let pointer else { return -1; }
  let runtime = Unmanaged<Runtime>.fromOpaque(pointer).takeUnretainedValue();
  guard let buffer = runtime.device.makeBuffer(length: size, options: MTLResourceOptions.storageModeShared) else {
    return -1;
  }
  runtime.buffers.append(buffer);
  return 0;
}

@c(lmrb_runtime_create)
public func runtime_create() -> UnsafeMutableRawPointer? {
  do {
    let runtime = try Runtime();
    return Unmanaged.passRetained(runtime).toOpaque();
  } catch {
    return nil;
  }
}

@c(lmrb_runtime_destroy)
public func runtime_destroy(_ pointer: UnsafeMutableRawPointer?) {
  guard let pointer else { return }
  Unmanaged<Runtime>.fromOpaque(pointer).release()
}
