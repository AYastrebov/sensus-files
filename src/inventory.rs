// SPDX-License-Identifier: MIT
//! One UTF-8 JSON object per line. Walk the directory handles in depth-first order:
//! no screen limit, no list of all names in RAM, no opening the files we describe.
use super::{calendar, free_name, good_name, is_stick, join, visit, wide, Disk, Entry, Json, Report, Step,
            Watch, DEEPEST, FULL, LONGEST, PART, PROTECTED, TOO_LONG};
use alloc::{format, string::String};
use core::fmt::Write;

const BUFFER: usize = 32 * 1024;
const NAME: &str = "Files-tree.jsonl";

struct Tree<'a, D: Disk, W: Watch> {
    disk: &'a D,
    watch: &'a W,
    file: &'a mut D::File,
    pending: String,
    quoted: Json,
    report: &'a mut Report,
    bytes: u64,
    excluded: u32,
}

// Raw FILETIME is a string so readers using double precision keep every tick.
fn stamp(out: &mut String, key: &str, ticks: u64) {
    write!(out, ",\"{key}Utc\":").unwrap();
    if let Some((y, m, d, h, min)) = calendar(ticks) {
        write!(out, "\"{y:04}-{m:02}-{d:02}T{h:02}:{min:02}:{:02}.{:07}Z\"",
               ticks / 10_000_000 % 60, ticks % 10_000_000).unwrap();
    } else {
        out.push_str("null");
    }
    write!(out, ",\"{key}Ticks\":\"{ticks}\"").unwrap();
}

impl<D: Disk, W: Watch> Tree<'_, D, W> {
    // Both buffers are reused. Formatting into a String cannot fail.
    fn text(&mut self, name: &[u16]) {
        self.quoted.0.clear();
        self.quoted.text(name);
        self.pending.extend(char::decode_utf16(self.quoted.0.iter().copied()).map(|c| c.unwrap_or(char::REPLACEMENT_CHARACTER)));
    }

    fn record(&mut self, kind: &str, path: &[u16]) {
        write!(self.pending, "{{\"type\":\"{kind}\",\"path\":").unwrap();
        self.text(path);
    }

    fn flush(&mut self) -> Step {
        if !self.pending.is_empty() {
            self.disk.write(self.file, self.pending.as_bytes())?;
            self.pending.clear();
        }
        Ok(())
    }

    fn line(&mut self) -> Step {
        if self.watch.stopped() { return Err(0) }
        self.pending.push_str("}\n");
        if self.pending.len() >= BUFFER { self.flush()? }
        Ok(())
    }

    fn issue(&mut self, path: &[u16], code: u32) -> Step {
        self.report.skipped += 1;
        self.record("error", path);
        write!(self.pending, ",\"code\":{code}").unwrap();
        self.line()
    }

    fn describe(&mut self, path: &[u16], depth: u32, e: &Entry) -> Step {
        self.record(if e.dir { "folder" } else { "file" }, path);
        write!(self.pending, ",\"depth\":{depth},\"name\":").unwrap();
        self.text(&e.name);
        if e.dir {
            self.report.folders += 1;
        } else {
            self.report.files += 1;
            self.bytes = self.bytes.saturating_add(e.size);
            let ext = e.name.iter().rposition(|&c| c == b'.' as u16).filter(|&i| i > 0)
                .map_or(&[][..], |i| &e.name[i + 1..]);
            self.pending.push_str(",\"extension\":");
            self.text(ext);
        }
        let a = e.attributes;
        write!(self.pending, ",\"bytes\":{},\"attributes\":{a},\"oid\":{}", e.size, e.oid).unwrap();
        write!(self.pending, ",\"readOnly\":{},\"hidden\":{},\"system\":{},\"archive\":{}",
               a & 1 != 0, a & 2 != 0, a & 4 != 0, a & 32 != 0).unwrap();
        stamp(&mut self.pending, "created", e.created);
        stamp(&mut self.pending, "accessed", e.accessed);
        stamp(&mut self.pending, "modified", e.time);
        self.line()?;
        self.watch.progress(self.report.files, self.report.folders, 0);
        Ok(())
    }

    fn entry(&mut self, parent: &[u16], depth: u32, e: Entry) -> Step {
        if depth == 0 && e.dir && is_stick(&e.name) {
            self.excluded += 1;
            return Ok(());
        }
        let path = join(parent, &e.name);
        self.describe(&path, depth + 1, &e)?;
        if !e.dir { return Ok(()) }
        // a link to another place (0x400) is named and not entered, as in a copy to a stick
        if !good_name(&e.name) || e.attributes & 0x400 != 0 { return self.issue(&path, PROTECTED) }
        // as deep as the rest of this app goes: each level is a frame on the thread's stack
        if depth + 1 > DEEPEST { return self.issue(&path, TOO_LONG) }
        // FindFirstFileW needs room for the extra backslash and wildcard.
        if path.len() + 2 > LONGEST { return self.issue(&path, TOO_LONG) }
        self.walk(&path, depth + 1)
    }

    fn walk(&mut self, path: &[u16], depth: u32) -> Step {
        if self.watch.stopped() { return Err(0) }
        let before = (self.report.files, self.report.folders, self.bytes, self.report.skipped);
        if let Some(code) = visit(self.disk, path, |e| self.entry(path, depth, e))? {
            if depth == 0 && self.report.files == 0 && self.report.folders == 0 { return Err(code) }
            self.issue(path, code)?;
        }
        self.record(if depth == 0 { "summary" } else { "subtree" }, path);
        write!(self.pending, ",\"files\":{},\"folders\":{},\"bytes\":{},\"errors\":{}",
               self.report.files - before.0, self.report.folders - before.1,
               self.bytes - before.2, self.report.skipped - before.3).unwrap();
        if depth == 0 {
            write!(self.pending, ",\"complete\":{},\"excludedUsb\":{}", self.report.skipped == 0, self.excluded).unwrap();
        }
        self.line()
    }
}

fn save<D: Disk, W: Watch>(d: &D, w: &W, to: &[u16], report: &mut Report) -> Step {
    if w.stopped() { return Err(0) }
    if d.space(to).is_some_and(|(free, _)| free == 0) { return Err(FULL) }
    let dest = free_name(d, to, &wide(NAME), false)?;
    let part = free_name(d, to, &wide(&format!("{NAME}{PART}")), false)?;
    let mut file = d.create(&part)?;
    let result = (|| {
        let mut tree = Tree {
            disk: d, watch: w, file: &mut file, pending: String::with_capacity(BUFFER + 4096), quoted: Json::default(),
            report, bytes: 0, excluded: 0,
        };
        let root = wide("\\");
        tree.record("root", &root);
        tree.pending.push_str(",\"depth\":0,\"format\":\"Files-tree/1\",\"contents\":false");
        tree.line()?;
        tree.walk(&root, 0)?;
        tree.flush()?;
        d.finish(file, 0)?;
        if w.stopped() { return Err(0) }
        d.rename(&part, &dest)
    })();
    if result.is_err() {
        // Only this job's CREATE_NEW succeeded here. Never remove an older export.
        let _ = d.unlink(&part);
    } else {
        report.output = dest;
    }
    result
}

pub(super) fn export<D: Disk, W: Watch>(d: &D, w: &W, to: &[u16]) -> Report {
    let mut report = Report::default();
    if let Err(code) = save(d, w, to, &mut report) {
        report.stopped = code == 0;
        report.error = code;
    }
    report
}
