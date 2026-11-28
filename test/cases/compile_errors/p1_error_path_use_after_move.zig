export fn f(a: i32) !i32 {
    var v: i32 = a;
    const m = luovuta v;
    _ = m;
    errdefer _ = v;
    try fail();
    return 0;
}

fn fail() !void {
    return error.Foo;
}

// error
//
// :5:18: error: use after move of 'v'
// :3:15: note: moved here
