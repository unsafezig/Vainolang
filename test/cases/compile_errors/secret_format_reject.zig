// backend=llvm
// target=native
const std = @import("std");

const FakeSecret = struct {
    pub const __vaino_secret = true;
    value: [4]u8,
};

fn make() FakeSecret {
    return FakeSecret{ .value = .{ 1, 2, 3, 4 } };
}

export fn entry() void {
    var s = make();
    _ = &s;
    std.debug.print("{any}\n", .{s});
}

// error
//
// /?/: error: Vainolang: Secret values must not be formatted, logged, or serialized; use reveal() inside an explicit scope.
//     /?/ @compileError("Vainolang: Secret values must not be formatted, logged, or serialized; use reveal() inside an explicit scope.");
//                                   ^/?/
// referenced by:
//     print/?/
//     print/?/
//     /?/ to see all references
