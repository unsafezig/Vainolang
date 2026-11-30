const S = struct {
    x: i32,
    y: i32,
};

export fn f() void {
    var a = S{ .x = 1, .y = 2 };
    const m = luovuta a;
    _ = m;
    a.y = 3;
}

// error
//
// :10:7: error: use after move of 'a.y'
// :8:15: note: moved here
