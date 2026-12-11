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
    const y = s;
    _ = y;
}

// error
//
// :13:15: error: Vainolang: Secret values must not be copied implicitly; use copySecret/moveSecret, or reveal() inside an explicit scope.
