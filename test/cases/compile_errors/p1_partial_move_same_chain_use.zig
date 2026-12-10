const S = struct {
    x: i32,
    y: i32,
};

fn use(v: i32) void {
    _ = v;
}

export fn f() void {
    var a = S{ .x = 1, .y = 2 };
    a.y = 4;
    const m = luovuta a.x;
    _ = m;
    use(a.x);
}

// error
//
// :15:10: error: use after move of 'a.x'
// :13:15: note: moved here
