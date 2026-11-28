var g: u8 = 0;

fn release(p: *u8) void {
    p.* += 1;
}

fn use(p: *const u8) void {
    g = p.*;
}

export fn f() !void {
    var buf: u8 = 7;
    defer release(&buf);
    const r = lainaa buf;
    use(r);
    try fail();
}

fn fail() !void {
    return error.Foo;
}

// compile
// backend=llvm
// target=native
