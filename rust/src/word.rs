use std::ffi::{CStr, CString, c_char};
use std::ptr::null_mut;

use undoc::doc::DocParser;
use undoc::model::{Block, Document, Table};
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
    read_document(path, limit, true, render_word_markdown)
}

fn render_word_markdown(document: &mut Document) -> Option<String> {
    for section in &mut document.sections {
        // Some legacy documents put an entire article in a single-column
        // table. Let that text flow across the reader's full width.
        if !matches!(section.content.as_slice(), [Block::Table(table)] if is_article_table(table)) {
            continue;
        }
        if let Some(Block::Table(table)) = section.content.pop() {
            section.content = table
                .rows
                .into_iter()
                .flat_map(|row| row.cells)
                .flat_map(|cell| cell.content)
                .map(Block::Paragraph)
                .collect();
        }
    }
    to_markdown(document, &word_render_options()).ok()
}

fn is_article_table(table: &Table) -> bool {
    table.caption.is_none()
        && table.rows.len() > 1
        && table.rows.iter().all(|row| match row.cells.as_slice() {
            [cell] => {
                !row.is_header
                    && !cell.is_header
                    && !cell.has_spans()
                    && cell.nested_tables.is_empty()
                    && cell.background.is_none()
                    && cell.background_image.is_none()
                    && cell
                        .content
                        .iter()
                        .flat_map(|paragraph| &paragraph.runs)
                        .filter(|run| run.line_break)
                        .nth(1)
                        .is_some()
            }
            _ => false,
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
    render: impl FnOnce(&mut Document) -> Option<String>,
) -> *mut c_char {
    super::guard(null_mut(), || {
        if path.is_null() {
            return null_mut();
        }
        let Ok(path) = unsafe { CStr::from_ptr(path) }.to_str() else {
            return null_mut();
        };
        let Ok(mut document) = DocParser::open(path).and_then(|mut parser| parser.parse()) else {
            return null_mut();
        };
        let Some(mut text) = render(&mut document) else {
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

#[cfg(test)]
mod tests {
    use super::*;
    use undoc::model::{Cell, Row, Section, TextRun};

    #[test]
    fn article_flows_as_text_but_data_table_keeps_its_columns() {
        let mut article = Cell::with_text("Article title");
        let runs = &mut article.content[0].runs;
        runs[0].line_break = true;
        let mut next = TextRun::plain("First line");
        next.line_break = true;
        runs.push(next);
        runs.push(TextRun::plain("Second line"));

        for tabular in [false, true] {
            let mut document = Document::new();
            let mut section = Section::new(0);
            let mut row = Row::new();
            row.add_cell(article.clone());
            if tabular {
                row.add_cell(Cell::with_text("Data column"));
            }
            let mut table = Table::new();
            table.add_row(row.clone());
            table.add_row(row);
            section.content.push(Block::Table(table));
            document.sections.push(section);

            let markup = render_word_markdown(&mut document).unwrap();
            assert_eq!(markup.starts_with('|'), tabular);
            assert!(markup.contains("Second line"));
            if !tabular {
                assert!(markup.contains("Article title  \nFirst line"));
            }
        }
    }
}
