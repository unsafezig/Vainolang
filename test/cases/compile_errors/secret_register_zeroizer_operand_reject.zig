fn wipe(p: *[4]u8) void {
    @memset(p, 0);
}

export fn entry() void {
    var s = [4]u8{ 1, 2, 3, 4 };
    _ = &s;
    _ = wipe;
    @registerZeroizer(123, wipe);
}

// error
//
// :9:23: error: @registerZeroizer operand must be a local variable
