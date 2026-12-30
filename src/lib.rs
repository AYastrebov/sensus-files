// SPDX-License-Identifier: MIT
//! Between main.qml and the files. The page asks with one text, its fields on lines of their own; the answers are JSON, in the property `reply`.
//!
//!   places                       -> {"is":"places","rows":[{"path","name","note","kind","free","size"}]}, also when a stick comes or goes
//!   list PATH                    -> {"is":"list","path","rows":[[name, folder, size, date, hidden]],"more","into","free"} or "error"
//!   open PATH                    -> {"is":"open","path","kind":"picture|text|other", ...} or "error"
//!   folder PATH                  -> a list with "made", the new folder's name
//!   copy|move TO ITEM...         -> {"is":"job","what","files","of","permille"} now and then, with "end":true the last
//!   tree STICK                   -> a job with file/folder counts and the final inventory path
//!   usb STICK ITEM...            -> copy straight to an attached USB root
//!   delete ITEM...               -> the same
//!   stop
//!
//! Disk work is never done on the GUI thread, for a sick stick can take seconds. The kit's crate `sensus` calls the methods of `Files` on that thread.
#![no_std]
extern crate alloc;
mod ce;
#[allow(dead_code)] mod files;

use alloc::{format, vec::Vec};
use core::{mem::{replace, take}, sync::atomic::{AtomicBool, AtomicU32, Ordering::{Acquire, Relaxed, Release}}};
use ce::Ce;
use files::{Disk, wide, Json, Rules, View, Watch, What, Wide};
use sensus::{disk, log, now, page, unit::{self, Line, News, Task}};

struct Files {
    own: Wide,
    disk: Ce,
    /// Looks at the disk, one after the other. The page waits for the last folder only, so an older wish is dropped.
    looks: Vec<Vec<Wide>>,
    looking: bool,
    job: Option<Task>,
    told: u32,
    sticks: u32,
    beat: u32,
    number: u32,
}
sensus::app! { Files, "files", app_ask(text) => asked }

/// Files in all that the job has to do
static OF: AtomicU32 = AtomicU32::new(0);
static FILES: AtomicU32 = AtomicU32::new(0);
static WORKING: AtomicBool = AtomicBool::new(false);
struct Eye<'a>(&'a Line, What);
impl Watch for Eye<'_> {
    fn stopped(&self) -> bool { self.0.stopped() }
    fn progress(&self, files: u32, of: u32, permille: u32) {
        FILES.store(files, Relaxed);
        OF.store(of, Relaxed);
        // No total for an inventory. Wake the page as the counts change.
        self.0.progress(if self.1 == What::Tree || (self.1 == What::Usb && of == 0) { files + of + 1 } else { permille + 1 })
    }
}

impl sensus::App for Files {
    fn start() -> Self {
        let (mut own, disk) = (disk::own(), Ce);
        own.extend(wide("files"));
        if disk.stat(&own).is_none() { if let Err(e) = disk.mkdir(&own) { log(&format!("no folder of its own: error {e}")) } }
        Files { own, disk, looks: [[wide("places")].into()].into(), looking: false, job: None, told: 0, sticks: disk::sticks_mark(), beat: 0, number: 0 }
    }
    fn beat(&mut self) {
        self.beat += 1;
        if self.beat % 50 == 0 {
            let s = disk::sticks_mark();
            if replace(&mut self.sticks, s) != s { log("the USB sticks have changed"); self.look([wide("places")].into()) }
        }
        self.next_look()
    }
    /// A copy that is not whole must not stay.
    fn end(&mut self) {
        let Some(job) = self.job.take() else { return };
        job.stop();
        log(if sensus::wait(|| !WORKING.load(Acquire)) { "closed: the work is stopped" } else { "closed in the middle of the work" })
    }
}

impl Files {
    /// Each has a number of its own: Qt tells the page of a property only when its value has changed.
    fn reply(&mut self, j: Json) {
        self.number = self.number.wrapping_add(1);
        let mut r = wide(&format!("{{\"n\":{},", self.number));
        r.extend_from_slice(&j.0[1..]);
        page::set_wide("reply", &r)
    }

    fn asked(&mut self, text: Wide) {
        let f: Vec<Wide> = text.split(|c| *c == 10).map(|f| f.to_vec()).collect();
        let is = |s: &str| f[0] == wide(s);
        if is("tree") {
            if f.len() != 2 { return self.ended(What::Tree, &files::Report { error: files::PROTECTED, ..Default::default() }) }
            return self.work(What::Tree, Vec::new(), f[1].clone());
        }
        let what = if is("usb") { What::Usb } else if is("copy") { What::Copy } else if is("move") { What::Move } else if is("delete") { What::Delete } else if is("stop") {
            if let Some(j) = &self.job { j.stop() }
            return
        } else { return self.look(f) };
        let skip = if what == What::Delete { 1 } else { 2 };
        if f.len() <= skip { return self.ended(what, &files::Report::default()) } // the page waits for an end
        self.work(what, f[skip..].to_vec(), if skip == 2 { f[1].clone() } else { Vec::new() })
    }

    /* ---- looking ---- */

    fn look(&mut self, f: Vec<Wide>) {
        let places = f[0] == wide("places");
        if f[0] != wide("folder") { self.looks.retain(|l| l[0] == wide("folder") || (l[0] == wide("places")) != places) }
        self.looks.push(f)
    }

    fn next_look(&mut self) {
        if self.looking || self.looks.is_empty() { return }
        let (f, own, disk) = (self.looks.remove(0), self.own.clone(), self.disk);
        self.looking = true;
        let begun = unit::background(move |_| see(&disk, &Rules { own }, &f), |n| if let News::Done(j) = n { Files::with(|a| { a.looking = false; a.reply(j) }) });
        if begun.is_none() { self.looking = false; self.reply(trouble("list", &[], 8)) }
    }

    /* ---- working ---- */

    fn ended(&mut self, what: What, r: &files::Report) {
        let mut j = Json::default();
        j.raw(&format!("{{\"is\":\"job\",\"end\":true,\"what\":\"{}\",\"files\":{},\"items\":{},\"skipped\":{},\"error\":{},\"stopped\":{},\"first\":", name(what), r.files, r.items, r.skipped, r.error, r.stopped))
            .text(&r.first).raw(&format!(",\"folders\":{},\"needed\":{},\"available\":{},\"output\":", r.folders, r.needed, r.available)).text(&r.output).raw("}");
        self.reply(j)
    }

    fn work(&mut self, what: What, items: Vec<Wide>, to: Wide) {
        if self.job.is_some() { return }
        let (own, disk) = (self.own.clone(), self.disk);
        log(&format!("{} of {} begins", name(what), items.len()));
        OF.store(0, Relaxed);
        FILES.store(0, Relaxed);
        WORKING.store(true, Relaxed);
        self.job = unit::background(move |line| { let r = files::work(&disk, &Eye(line, what), &Rules { own }, what, &items, &to); WORKING.store(false, Release); r }, move |n| Files::with(|a| match n {
            News::Progress(p) => {
                let t = now();
                if t.wrapping_sub(a.told) < 200 { return }
                a.told = t;
                let mut j = Json::default();
                j.raw(&format!("{{\"is\":\"job\",\"what\":\"{}\",\"files\":{},\"of\":{},\"permille\":{}}}", name(what), FILES.load(Relaxed), OF.load(Relaxed), if what == What::Tree || (what == What::Usb && OF.load(Relaxed) == 0) { 0 } else { p.saturating_sub(1) }));
                a.reply(j)
            }
            News::Done(r) => {
                log(&format!("{} ends: {} files, {} left out, error {}{}", name(what), r.files, r.skipped, r.error, if r.stopped { ", stopped" } else { "" }));
                a.job = None;
                a.ended(what, &r);
                a.look([wide("places")].into())
            }
        }));
        if self.job.is_none() {
            WORKING.store(false, Relaxed);
            self.ended(what, &files::Report { error: 8, ..Default::default() })
        }
    }
}

fn trouble(is: &str, path: &[u16], error: u32) -> Json { let mut j = Json::default(); j.raw(&format!("{{\"is\":\"{is}\",\"path\":")).text(path).raw(&format!(",\"error\":{error}}}")); j }
/// JavaScript numbers hold it exactly up to 2^53
fn free(j: &mut Json, d: &Ce, dir: &[u16]) { if let Some((free, size)) = d.space(dir) { j.raw(&format!(",\"free\":{free},\"size\":{size}")); } }

fn see(d: &Ce, rules: &Rules, f: &[Wide]) -> Json {
    let path = f.get(1).map_or(&[][..], |p| &p[..]);
    if f[0] == wide("places") { return places(d, rules) }
    if f[0] == wide("open") { return open(d, path) }
    let mut made = None;
    if f[0] == wide("folder") {
        match files::new_folder(d, rules, path) { Ok(p) => made = Some(p), Err(e) => return trouble("folder", path, e) }
    }
    let (rows, more) = match files::folder(d, path) { Ok(r) => r, Err(e) => { log(&format!("a folder cannot be listed: error {e}")); return trouble("list", path, e) } };
    let mut j = Json::default();
    j.raw("{\"is\":\"list\",\"path\":").text(path).raw(&format!(",\"more\":{more},\"into\":{}", rules.accepts(path)));
    if path.len() > 1 { free(&mut j, d, path) }
    if let Some((_, name)) = made.as_deref().and_then(files::split) { j.raw(",\"made\":").text(name); }
    j.raw(",\"rows\":[");
    for (i, e) in rows.iter().enumerate() {
        if i > 0 { j.raw(","); }
        j.raw("[").text(&e.name).raw(&format!(",{},{},\"{}\",{}]", e.dir as u8, e.size, files::date(disk::local(e.time)), ((e.attributes & 2) != 0) as u8));
    }
    j.raw("]}");
    j
}

fn open(d: &Ce, path: &[u16]) -> Json {
    let Some(e) = d.stat(path) else { return trouble("open", path, files::GONE) };
    let v = match files::view(d, path) { Ok(v) => v, Err(e) => return trouble("open", path, e) };
    let mut j = Json::default();
    j.raw("{\"is\":\"open\",\"path\":").text(path).raw(&format!(",\"bytes\":{},\"date\":\"{}\",\"kind\":", e.size, files::date(disk::local(e.time))));
    match v {
        View::Picture { w, h, fits } => { j.raw(&format!("\"picture\",\"w\":{w},\"h\":{h},\"fits\":{fits}}}")); }
        View::Text { text, cut } => { j.raw(&format!("\"text\",\"cut\":{cut},\"text\":")).text(&text).raw("}"); }
        View::Other => { j.raw("\"other\"}"); }
    }
    j
}

/// What the volumes hold: docs of this project, from the paths that the unit's programs name
const DISKS: [(&str, &str, &str); 12] = [
    ("\\HDD", "Speech", "Hard disk"), ("\\HDD2", "Maps", "Hard disk 2"), ("\\HDD3", "Apps", "Hard disk 3"), ("\\HDD4", "Music database", "Hard disk 4"),
    ("\\HDD5", "Address book, navigation", "Hard disk 5"), ("\\HDD6", "Browser, logs", "Hard disk 6"), ("\\HDD7", "Installations", "Hard disk 7"), ("\\HDD8", "Hard disk 8", ""), ("\\HDD9", "Hard disk 9", ""),
    ("\\SD", "Settings of the unit", "Flash memory"), ("\\SD2", "Programs of the unit", "Flash memory 2"), ("\\SD3", "Flash memory 3", ""),
];

fn places(d: &Ce, rules: &Rules) -> Json {
    let mut j = Json::default();
    j.raw("{\"is\":\"places\",\"rows\":[");
    let mut first = true;
    let mut add = |path: &[u16], name: &str, note: &str, kind: &str| {
        if !take(&mut first) { j.raw(","); }
        j.raw("{\"path\":").text(path).raw(&format!(",\"name\":\"{name}\",\"note\":\"{note}\",\"kind\":\"{kind}\""));
        if path.len() > 1 { free(&mut j, d, path) }
        j.raw("}");
    };
    let all = files::folder(d, &wide("\\")).map_or(Vec::new(), |r| r.0);
    let sticks: Vec<Wide> = all.iter().filter(|e| e.dir).map(|e| files::join(&wide("\\"), &e.name)).filter(|p| rules.accepts(p)).collect();
    for (i, p) in sticks.iter().enumerate() { add(p, &if sticks.len() > 1 { format!("USB stick {}", i + 1) } else { "USB stick".into() }, "", "usb") }
    if d.stat(&rules.own).is_some() { add(&rules.own, "My files", "On the unit's hard disk", "own") }
    for (path, name, note) in DISKS { if all.iter().any(|e| e.dir && files::same(&e.name, &wide(&path[1..]))) { add(&wide(path), name, note, "unit") } }
    add(&wide("\\"), "All folders", "The whole unit", "unit");
    j.raw("]}");
    j
}

fn name(what: What) -> &'static str { match what { What::Copy => "copy", What::Move => "move", What::Delete => "delete", What::Tree => "tree", What::Usb => "usb" } }
