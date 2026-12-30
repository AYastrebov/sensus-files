// SPDX-License-Identifier: MIT
//! The unit's disk, as files.rs asks for it. The kit's crate does the work; tests/files.rs puts a folder of the PC in its place.
use crate::files::{Disk, Entry};
use sensus::disk;

fn entry(e: disk::Entry) -> Entry { Entry { name: e.name, dir: e.dir, size: e.size, attributes: e.attributes, oid: e.id, created: e.created, accessed: e.accessed, time: e.written } }

impl Disk for disk::Disk {
    type File = disk::File;
    fn list(&self, dir: &[u16], each: &mut dyn FnMut(Entry) -> bool) -> Result<(), u32> { self.list(dir, &mut |e| each(entry(e))) }
    fn stat(&self, path: &[u16]) -> Option<Entry> { self.stat(path).map(entry) }
    fn open(&self, path: &[u16]) -> Result<disk::File, u32> { self.open(path) }
    fn read(&self, f: &mut disk::File, to: &mut [u8]) -> Result<usize, u32> { self.read(f, to) }
    fn create(&self, path: &[u16]) -> Result<disk::File, u32> { self.create(path) }
    fn write(&self, f: &mut disk::File, bytes: &[u8]) -> Result<(), u32> { self.write(f, bytes) }
    fn finish(&self, f: disk::File, time: u64) -> Result<(), u32> { self.finish(f, time) }
    fn mkdir(&self, path: &[u16]) -> Result<(), u32> { self.mkdir(path) }
    fn unlink(&self, path: &[u16]) -> Result<(), u32> { self.unlink(path) }
    fn rmdir(&self, path: &[u16]) -> Result<(), u32> { self.rmdir(path) }
    fn rename(&self, from: &[u16], to: &[u16]) -> Result<(), u32> { self.rename(from, to) }
    fn space(&self, dir: &[u16]) -> Option<(u64, u64)> { self.space(dir) }
}
