export fn f() void {
    var buf: [8]u8 = .{ 0, 0, 0, 0, 0, 0, 0, 0 };
    {
        const r = lainaa buf;
        const s = buf[0..2];
        _ = s;
        _ = r;
    }
    const m = lainaa mut buf;
    const t = buf[2..4];
    _ = t;
    _ = m;
}

// error
//
// :5:22: error: cannot borrow slice of borrowed variable 'buf'
// :4:19: note: borrow is live here
