const S = struct {
    x: i32,
    y: i32,
};

export fn f() void {
    var a = S{ .x = 1, .y = 2 };
    const r = lainaa a;
    a.y = 3;
    _ = r;
}

// error
//
// :9:7: error: cannot assign to borrowed variable 'a'
// :8:15: note: borrow is live here
