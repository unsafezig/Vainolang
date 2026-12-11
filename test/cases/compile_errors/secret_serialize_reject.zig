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
    var buf: [64]u8 = undefined;
    _ = std.json.stringify(s, .{}, std.io.fixedBufferStream(&buf).writer());
}

// error
//
// /?/: error: Vainolang: Secret values must not be formatted, logged, or serialized; use reveal() inside an explicit scope.
//     /?/ @compileError("Vainolang: Secret values must not be formatted, logged, or serialized; use reveal() inside an explicit scope.");
//     ^/?/
// referenced by:
//     write/?/
//     /?/
//     entry: /?/:18:9
//     /?/ to see all references
