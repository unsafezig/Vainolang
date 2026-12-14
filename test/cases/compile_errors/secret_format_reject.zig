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
// ENFORCEMENT NOTE (Phase VIII S1): the Sema copy gate fires FIRST here.
// Passing `s` by value into `print` materializes a Secret-typed store during
// call analysis, before the callee body (and its `isVainoSecret` guard) is
// reached. The `lib/std` guards remain as defense-in-depth for flows Sema
// never stores (e.g. comptime). Either way compilation fails deterministically.
//
// /?/: error: Vainolang: Secret values must not be copied implicitly; use copySecret/moveSecret, or reveal() inside an explicit scope.
//             'f' => return value.format(w),
//                                   ^/?/
// referenced by:
//     print/?/
//     print/?/
//     /?/ to see all references
