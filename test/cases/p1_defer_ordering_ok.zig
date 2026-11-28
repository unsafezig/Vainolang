var g: u8 = 0;

fn release(p: *u8) void {
    p.* += 1;
}

fn use(p: *const u8) void {
    g = p.*;
}

fn fail() !void {
    return error.Foo;
}

fn h() !void {
    var buf: u8 = 7;
    defer release(&buf);
    const r = lainaa buf;
    use(r);
    try fail();
}

export fn f() void {
    h() catch {};
}

// compile
// backend=llvm
// target=native
