export fn f(i: usize) void {
    var buf: [8]u8 = .{ 0, 0, 0, 0, 0, 0, 0, 0 };
    const m = lainaa mut buf;
    buf[i] = 1;
    m.* = .{ 0, 0, 0, 0, 0, 0, 0, 0 };
}

// error
//
// :4:8: error: cannot assign to borrowed variable 'buf'
// :3:15: note: borrow is live here
