export fn f() *const u8 {
    var x: u8 = 7;
    vaara "p1_vaara_no_escape" {
        const r = lainaa x;
        return r;
    }
}

// error
//
// :5:9: error: cannot return borrowed value
