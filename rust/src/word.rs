use std::ffi::{CStr, CString, c_char};
use std::ptr::null_mut;

use undoc::doc::DocParser;
use undoc::model::Document;
use undoc::render::{RenderOptions, to_markdown};

/// Reads a binary Word document as UTF-8 text. A nonzero limit returns only
/// a prefix ending at a UTF-8 character boundary. Free with `rdoc_text_free`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn rdoc_read_text(path: *const c_char, limit: usize) -> *mut c_char {
    read_document(path, limit, false, |document| Some(document.plain_text()))
}

/// Reads headings, paragraphs, lists and table cells as markup for the reader.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn rdoc_read_markdown(path: *const c_char, limit: usize) -> *mut c_char {
    read_document(path, limit, true, |document| {
        to_markdown(document, &word_render_options()).ok()
    })
}

fn word_render_options() -> RenderOptions {
    RenderOptions {
        preserve_line_breaks: true,
        max_heading_level: 6,
        include_images: false,
        ..RenderOptions::default()
    }
}

fn read_document(
    path: *const c_char,
    limit: usize,
    prefer_complete_lines: bool,
    render: impl FnOnce(&Document) -> Option<String>,
) -> *mut c_char {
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
        let Some(mut text) = render(&document) else {
            return null_mut();
        };
        text.retain(|character| character != '\0');
        if limit != 0 && text.len() > limit {
            let boundary = text.floor_char_boundary(limit);
            let end = if prefer_complete_lines {
                text[..boundary]
                    .rfind('\n')
                    .filter(|index| *index > 0)
                    .unwrap_or(boundary)
            } else {
                boundary
            };
            text.truncate(end);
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
