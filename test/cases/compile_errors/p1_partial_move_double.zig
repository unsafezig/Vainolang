const S = struct {
    x: i32,
    y: i32,
};

export fn f() void {
    var a = S{ .x = 1, .y = 2 };
    a.y = 4;
    const m = luovuta a.x;
    _ = m;
    const n = luovuta a.x;
    _ = n;
}

// error
//
// :11:15: error: double move of 'a.x'
// :9:15: note: already moved here
