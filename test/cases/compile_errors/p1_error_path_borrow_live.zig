export fn f() !void {
    var buf: u8 = 7;
    const r = lainaa mut buf;
    try fail();
    r.* = 1;
}

fn fail() !void {
    return error.Foo;
}

// error
//
// :4:5: error: mut borrow of 'buf' live across error exit
// :3:15: note: borrow is live here
