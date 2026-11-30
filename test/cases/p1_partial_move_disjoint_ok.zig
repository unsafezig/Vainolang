const S = struct {
    x: i32,
    y: i32,
};

fn use(v: i32) void {
    _ = v;
}

export fn f() void {
    var a = S{ .x = 1, .y = 2 };
    const m = luovuta a.x;
    _ = m;
    use(a.y);
    a.y = 5;
}

// compile
// backend=llvm
// target=native
