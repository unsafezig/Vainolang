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
}

// error
//
// :14:9: error: use after move of 'a'
// :12:15: note: moved here
