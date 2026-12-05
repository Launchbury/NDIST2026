// abi-smoke.rs - A Rust part, in miniature, binding the PQ-TFTP C API.
//
// Declares a few of the C API's types and functions by hand with
// #[repr(C)] and extern "C", links against the C skeleton, and checks that
// what crosses the boundary is what C put there.  It shows that a part
// written in Rust composes with parts written in C through the ABI rules of
// icd/07-c-api.md, without generated bindings.
//
// Built and run by tools/check-c-api.sh, step 4.
//
// Copyright (C) 2026 Sigil Logic
// SPDX-License-Identifier: CC-BY-NC-SA-4.0
// Licensed under the Creative Commons Attribution-NonCommercial-ShareAlike
// 4.0 International License; see LICENSE in this exercise's top directory.

use std::ffi::CStr;
use std::os::raw::c_char;

#[repr(C)]
struct PqtBuildParams {
    api_version: u32,
    features: u32,
    blksize_max: u16,
    max_options: u16,
    tsize_max: u32,
    timeout_min_s: u8,
    timeout_max_s: u8,
    retransmit_max: u8,
    auth_failure_max: u8,
    session_table_max: u16,
    reserved: u16,
}

#[repr(C)]
struct PqtComponentInfo {
    part: *const c_char,
    name: *const c_char,
    implementation: *const c_char,
    params: PqtBuildParams,
}

#[repr(C)]
struct PqtBytes {
    ptr: *const u8,
    len: usize,
}

#[repr(C)]
struct PqtCodecLimits {
    max_payload: u16,
    max_options: u16,
    pq_enabled: u8,
    reserved: [u8; 3],
}

const PQT_E_UNSUPPORTED: i32 = 4;

extern "C" {
    fn pqt_codec_info() -> *const PqtComponentInfo;
    fn pqt_transfer_info() -> *const PqtComponentInfo;
    fn pqt_xfer_state_size(blksize_max: u16) -> usize;
    // The packet is passed as an opaque out-pointer here; a real Rust part
    // would declare the full #[repr(C)] pqt_packet record.
    fn pqt_decode(datagram: PqtBytes, limits: *const PqtCodecLimits,
                  out: *mut u8, err: *mut i32) -> i32;
}

fn main() {
    unsafe {
        let c = &*pqt_codec_info();
        let t = &*pqt_transfer_info();
        let part = CStr::from_ptr(c.part).to_str().unwrap();
        assert_eq!(part, "F2");
        assert_eq!(CStr::from_ptr(t.part).to_str().unwrap(), "F1");
        // Composition check: both parts report the same build parameters.
        assert_eq!(c.params.blksize_max, t.params.blksize_max);
        assert_eq!(c.params.api_version, t.params.api_version);
        assert_eq!(c.params.blksize_max, 1428);
        let _ = pqt_xfer_state_size(1428);
        let dgram = [0u8, 1, b'f', 0, b'o', b'c', b't', b'e', b't', 0];
        let limits = PqtCodecLimits { max_payload: 512, max_options: 16,
                                      pq_enabled: 0, reserved: [0; 3] };
        let mut packet = vec![0u8; 4096];
        let mut err: i32 = -1;
        let st = pqt_decode(PqtBytes { ptr: dgram.as_ptr(), len: dgram.len() },
                            &limits, packet.as_mut_ptr(), &mut err);
        assert_eq!(st, PQT_E_UNSUPPORTED);
        println!("Rust bound F1 and F2 skeletons; build parameters agree (blksize_max {})",
                 c.params.blksize_max);
    }
}
