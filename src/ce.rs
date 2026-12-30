// SPDX-License-Identifier: MIT
//! The unit's disk, as files.rs asks for it. The kit's crate does the work; tests/files.rs puts a folder of the PC in its place.
use crate::files::{Disk, Entry};
use sensus::disk;

fn entry(e: disk::Entry) -> Entry { Entry { name: e.name, dir: e.dir, size: e.size, attributes: e.attributes, oid: e.id, created: e.created, accessed: e.accessed, time: e.written } }

#[derive(Clone, Copy)] pub struct Ce;
impl Disk for Ce {
    type File = disk::File;
    fn list(&self, dir: &[u16], each: &mut dyn FnMut(Entry) -> bool) -> Result<(), u32> { disk::list(dir, &mut |e| each(entry(e))) }
    fn stat(&self, path: &[u16]) -> Option<Entry> { disk::stat(path).map(entry) }
    fn open(&self, path: &[u16]) -> Result<disk::File, u32> { disk::File::open(path) }
    fn read(&self, f: &mut disk::File, to: &mut [u8]) -> Result<usize, u32> { f.read(to) }
    fn create(&self, path: &[u16]) -> Result<disk::File, u32> { disk::File::create(path) }
    fn write(&self, f: &mut disk::File, bytes: &[u8]) -> Result<(), u32> { f.write(bytes) }
    fn finish(&self, f: disk::File, time: u64) -> Result<(), u32> { f.finish(time) }
    fn mkdir(&self, path: &[u16]) -> Result<(), u32> { disk::mkdir(path) }
    fn unlink(&self, path: &[u16]) -> Result<(), u32> { disk::unlink(path) }
    fn rmdir(&self, path: &[u16]) -> Result<(), u32> { disk::rmdir(path) }
    fn rename(&self, from: &[u16], to: &[u16]) -> Result<(), u32> { disk::rename(from, to) }
    fn space(&self, dir: &[u16]) -> Option<(u64, u64)> { disk::space(dir) }
}
