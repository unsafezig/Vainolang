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
    var y = s;
    _ = &y;
}

// error
//
// Sema materializes `const` bindings lazily (no store until first
// materializing use), so a dead `const y = s` never trips the gate —
// correctly, as nothing is duplicated. `var` always materializes, and any
// materializing use of a `const` trips it there. This test pins the `var`
// shape: the error spans the whole binding declaration.
//
// :13:5: error: Vainolang: Secret values must not be copied implicitly; use copySecret/moveSecret, or reveal() inside an explicit scope.
//     var y = s;
//     ^~~~~~~~~
// referenced by:
//     entry: /?/:10:1
//     root: /?/start.zig:13:22
//     /?/ to see all references
