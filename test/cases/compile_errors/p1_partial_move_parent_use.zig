const S2 = struct {
    p: i32,
    q: i32,
};

const S = struct {
    x: S2,
    y: i32,
};

fn use(v: S2) void {
    _ = v;
}

export fn f() void {
    var a = S{ .x = .{ .p = 1, .q = 2 }, .y = 3 };
    a.y = 4;
    const m = luovuta a.x.p;
    _ = m;
    use(a.x);
}

// error
//
// :20:10: error: use after move of 'a.x'
// :18:15: note: moved here
