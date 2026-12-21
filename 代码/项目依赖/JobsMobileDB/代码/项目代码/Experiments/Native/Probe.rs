use std::ffi::{c_char, c_int, c_void};
use std::ptr::{null_mut, slice_from_raw_parts_mut};

#[repr(C)]
pub struct Bytes {
    data: *mut u8,
    size: usize,
}

type Ptr = *mut c_void;
extern "C" {
    fn sqlite3_open(path: *const c_char, db: *mut Ptr) -> c_int;
    fn sqlite3_exec(db: Ptr, sql: *const c_char, cb: Ptr, ctx: Ptr, err: Ptr) -> c_int;
    fn sqlite3_prepare_v2(
        db: Ptr,
        sql: *const c_char,
        len: c_int,
        stmt: *mut Ptr,
        tail: Ptr,
    ) -> c_int;
    fn sqlite3_bind_blob(
        stmt: Ptr,
        n: c_int,
        data: *const u8,
        len: c_int,
        destructor: Ptr,
    ) -> c_int;
    fn sqlite3_bind_int(stmt: Ptr, n: c_int, value: c_int) -> c_int;
    fn sqlite3_step(stmt: Ptr) -> c_int;
    fn sqlite3_reset(stmt: Ptr) -> c_int;
    fn sqlite3_finalize(stmt: Ptr) -> c_int;
    fn sqlite3_close(db: Ptr) -> c_int;
}

unsafe fn batch(path: *const c_char, data: &[u8], fail: bool) -> bool {
    let mut db = null_mut();
    let mut stmt = null_mut();
    let mut ok = sqlite3_open(path, &mut db) == 0
        && sqlite3_exec(
            db,
            c"PRAGMA synchronous=FULL;BEGIN IMMEDIATE".as_ptr(),
            null_mut(),
            null_mut(),
            null_mut(),
        ) == 0
        && sqlite3_prepare_v2(
            db,
            c"INSERT INTO sample VALUES(?,?)".as_ptr(),
            -1,
            &mut stmt,
            null_mut(),
        ) == 0
        && sqlite3_bind_blob(stmt, 2, data.as_ptr(), data.len() as i32, null_mut()) == 0;
    for i in 1..=101 {
        if !ok {
            break;
        }
        let id = if fail && i == 101 { 1 } else { i };
        ok = sqlite3_bind_int(stmt, 1, id) == 0
            && sqlite3_step(stmt) == 101
            && sqlite3_reset(stmt) == 0;
    }
    sqlite3_finalize(stmt);
    ok = ok && sqlite3_exec(db, c"COMMIT".as_ptr(), null_mut(), null_mut(), null_mut()) == 0;
    if !ok && !db.is_null() {
        sqlite3_exec(db, c"ROLLBACK".as_ptr(), null_mut(), null_mut(), null_mut());
    }
    sqlite3_close(db);
    ok
}

#[no_mangle]
pub unsafe extern "C" fn probe(
    abi: u32,
    data: *const u8,
    size: usize,
    path: *const c_char,
    fail: c_int,
) -> Bytes {
    let empty = Bytes {
        data: null_mut(),
        size: 0,
    };
    if abi != 1 || data.is_null() || size == 0 || size > (1 << 20) {
        return empty;
    }
    let mut copy = Vec::new();
    if copy.try_reserve_exact(size).is_err() {
        return empty;
    }
    copy.extend_from_slice(std::slice::from_raw_parts(data, size));
    if !path.is_null() && !batch(path, &copy, fail != 0) {
        return empty;
    }
    Bytes {
        data: Box::into_raw(copy.into_boxed_slice()) as *mut u8,
        size,
    }
}

#[no_mangle]
pub unsafe extern "C" fn release_probe(result: Bytes) {
    if !result.data.is_null() {
        drop(Box::from_raw(slice_from_raw_parts_mut(
            result.data,
            result.size,
        )));
    }
}
