fn wipe(p: *[4]u8) void {
    @memset(p, 0);
}

export fn entry() void {
    var s = [4]u8{ 1, 2, 3, 4 };
    _ = &s;
    @registerZeroizer(s, wipe);
    if (s[0] == 0) {
        @panic("wiped early");
    }
}

// compile
