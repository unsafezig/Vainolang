// backend=llvm
// target=native
//
// ENFORCEMENT NOTE (Phase VIII S1): same gate precedence as
// secret_format_reject — the Sema copy gate fires during receiver evaluation
// before the callee-body `isVainoSecret` guard is reached. The `entry:`
// frame below pins the user call site (col 29 = the call paren).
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
    var w: std.Io.Writer = .fixed(&buf);
    std.json.Stringify.value(s, .{}, &w) catch unreachable;
}

// error
//
// /?/: error: Vainolang: Secret values must not be copied implicitly; use copySecret/moveSecret, or reveal() inside an explicit scope.
//                 return v.jsonStringify(self);
//                        ^/?/
// referenced by:
//     value/?/
//     entry: /?/:19:29
//     /?/ to see all references
