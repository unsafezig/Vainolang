const S = struct {
    x: i32,
    y: i32,
};

fn use(v: i32) void {
    _ = v;
}
fn useS(v: S) void {
    _ = v;
}

export fn f() void {
    var a = S{ .x = 1, .y = 2 };
    const m = luovuta a.x;
    _ = m;
    a.y = 3;
    use(a.y);
    a = S{ .x = 4, .y = 5 };
    useS(a);
}

// compile
// backend=llvm
// target=native
