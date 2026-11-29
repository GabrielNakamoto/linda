// Source for the translate-c step (see build.zig `addTranslateC`).
// Zig 0.17 removed the @cImport builtin; this header replaces the include
// list formerly in src/capi.zig. Generated bindings are exposed as the
// "capi_gen" module, re-exported through src/capi.zig.
#ifndef LINDA_CAPI_H
#define LINDA_CAPI_H

// mlir CAPI
#include "mlir-c/RegisterEverything.h"
#include "mlir-c/IR.h"
#include "mlir-c/Target/LLVMIR.h"
#include "mlir-c/BuiltinTypes.h"
#include "mlir-c/BuiltinAttributes.h"
#include "mlir-c/Dialect/Bufferization.h"
#include "mlir-c/Dialect/Affine.h"
#include "mlir-c/Dialect/GPU.h"
#include "mlir-c/Dialect/NVVM.h"
#include "mlir-c/Conversion.h"
#include "mlir-c/Dialect/Func.h"

// custom mlir CAPI
#include "linda-c/MSL.h"
#include "linda-c/Passes.h"
#include "linda-c/Dialect.h"

#endif // LINDA_CAPI_H
