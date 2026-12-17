use std::ffi::{CStr, CString, c_char};
use std::ptr::null_mut;

use undoc::doc::DocParser;

/// Reads a binary Word document as UTF-8 text. A nonzero limit returns only
/// a prefix ending at a UTF-8 character boundary. Free with `rdoc_text_free`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn rdoc_read_text(path: *const c_char, limit: usize) -> *mut c_char {
    super::guard(null_mut(), || {
        if path.is_null() {
            return null_mut();
        }
        let Ok(path) = unsafe { CStr::from_ptr(path) }.to_str() else {
            return null_mut();
        };
        let Ok(document) = DocParser::open(path).and_then(|mut parser| parser.parse()) else {
            return null_mut();
        };
        let mut text = document.plain_text();
        text.retain(|character| character != '\0');
        if limit != 0 && text.len() > limit {
            text.truncate(text.floor_char_boundary(limit));
        }
        CString::new(text).map_or(null_mut(), CString::into_raw)
    })
}

#[unsafe(no_mangle)]
pub unsafe extern "C" fn rdoc_text_free(text: *mut c_char) {
    if !text.is_null() {
        drop(unsafe { CString::from_raw(text) });
    }
}
