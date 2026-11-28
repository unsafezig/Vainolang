export fn f() !void {
    var v: i32 = 0;
    const m = luovuta v;
    _ = m;
    defer _ = v;
    try fail();
}

fn fail() !void {
    return error.Foo;
}

// error
//
// :5:15: error: use after move of 'v'
// :3:15: note: moved here
