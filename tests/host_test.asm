// tests/host_test.asm — Portable Dual-Arch + macOS (sysv_x64, aapcs64, darwin_a64) Test Runner for sharkkhq/mex

if_abi darwin_a64
    org 0x100000000
    import "std/macho64_exe.asm" as mo_exe
    import "std/abi/darwin.asm" as dsys
else
    org 0x400000
    import "std/elf64_exe.asm" as elf_exe
    import "std/abi/linux.asm" as lsys
end
import "std/os/io.asm" as osio
import "std/mem.asm" as smem
import "std/hash/crc32c.asm" as crc32c
import "std/crypto/blake3.asm" as blake3
import "mex/mex.asm" as mex
import "mex/mex_mat.asm" as mmat
import "mex/mex_filter.asm" as mflt
import "mex/mex_text.asm" as mtxt
import "build/test_core.asm" as tc

ARENA_BYTES = 524288 // 512 KiB static BSS test arena

ehdr:
if_abi darwin_a64
    emit mo_exe.hdr_minimal_bss(entry=_start, base=ehdr, text_end=text_end, file_end=file_end, bss_size=bss_end - bss_start)
else
    emit elf_exe.wx(entry=_start, text_end=text_end, mem_end=bss_end)
end

contract print_str
    inputs    abi.arg0, abi.arg1
    outputs   none
    clobbers  abi.volatile_gp, flags
    stack_net 0
end

contract report_result
    inputs    abi.arg0, abi.arg1, abi.arg2
    outputs   none
    clobbers  abi.volatile_gp, flags
    stack_net 0
end

contract host_main
    inputs    none
    outputs   abi.ret0
    clobbers  abi.volatile, flags
    stack_net 0
end

align 16
_start:
if_abi darwin_a64
    bl host_main
    mov x16, dsys.SYS_EXIT
    svc 0x80
    brk 0
elseif_arch aarch64
    bl host_main
    mov x8, lsys.SYS_EXIT_GROUP
    svc 0
    brk 0
else
    and rsp, -16
    call host_main
    mov rdi, rax
    mov eax, lsys.SYS_EXIT_GROUP
    syscall
    ud2
end

align 16
print_str:
    do
        let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
        frame save abi.lr, align 16
            a2 := a1
            a1 := a0
            a0 = osio.STDOUT_FD
            invoke osio.write_all
        end
        ret
    end

// report_result(arg0=name_ptr, arg1=name_len, arg2=rc_i32)
align 16
report_result:
    do
        let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
        let t0 @ abi.t0, t1 @ abi.t1
        let s_name @ abi.s0, s_len @ abi.s1, s_rc @ abi.s2
        frame save abi.lr, abi.s0, abi.s1, abi.s2, align 16
            s_name := a0
            s_len  := a1
            s_rc   := a2
            if s_rc:32 == 0 then
                addr @a0, s_pass
                a1 = 6
                invoke print_str
                a0 := s_name
                a1 := s_len
                invoke print_str
                addr @a0, s_nl
                a1 = 1
                invoke print_str
            else
                addr @a0, s_fail
                a1 = 6
                invoke print_str
                a0 := s_name
                a1 := s_len
                invoke print_str
                addr @a0, s_nl
                a1 = 1
                invoke print_str
                addr @t0, n_fail
                t1 = mem64[t0]
                t1 += 1
                mem64[t0] = t1
            end
        end
        ret
    end

align 16
host_main:
    do
        let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
        let r0 @ abi.ret0
        let t0 @ abi.t0, t1 @ abi.t1
        frame save abi.lr, align 16
            // Test 1: Static multi-chunk 0-ULP lattice + qtangent32 + mex_filter
            addr @a0, test_arena
            movi @a1, ARENA_BYTES
            invoke tc.test_static_multichunk_and_filter
            a2 := r0
            addr @a0, s_t1
            a1 = s_t1_len
            invoke report_result

            // Test 2: Skinned + morphed rig/clip + Hamilton weights + O(V) seam-twin proof
            addr @a0, test_arena
            movi @a1, ARENA_BYTES
            invoke tc.test_skinned_morphed_seam_twins
            a2 := r0
            addr @a0, s_t2
            a1 = s_t2_len
            invoke report_result

            // Test 3: .mex text -> MEX_KIND_MAT & MEX_KIND_ASSET -> unaligned +3 round-trip
            addr @a0, test_arena
            movi @a1, ARENA_BYTES
            invoke tc.test_text_and_unaligned_roundtrip
            a2 := r0
            addr @a0, s_t3
            a1 = s_t3_len
            invoke report_result

            // Test 4: Adversarial matrix
            addr @a0, test_arena
            movi @a1, ARENA_BYTES
            invoke tc.test_adversarial_matrix
            a2 := r0
            addr @a0, s_t4
            a1 = s_t4_len
            invoke report_result

            addr @t0, n_fail
            t1 = mem64[t0]
            if t1 == 0 then
                addr @a0, s_all_ok
                a1 = s_all_ok_len
                invoke print_str
                r0 = 0
            else
                r0 = 1
            end
        end
        ret
    end

// Emit library text regions
emit osio.text
emit smem.text
emit crc32c.text
emit blake3.text
emit mex.text
emit mmat.text
emit mflt.text
emit mtxt.text
emit tc.text

align 16
emit crc32c.rodata
emit mtxt.rodata
emit tc.rodata

s_pass:     byte "PASS: "
s_fail:     byte "FAIL: "
s_nl:       byte 10
s_t1:       byte "static_multichunk_0ulp_and_filter"
s_t1_len    = 33
s_t2:       byte "skinned_morphed_hamilton_seam_twins"
s_t2_len    = 35
s_t3:       byte "text_compile_and_unaligned_plus3_roundtrip"
s_t3_len    = 42
s_t4:       byte "adversarial_validation_matrix"
s_t4_len    = 29
s_all_ok:   byte "ALL MEX TESTS PASSED (4/4 suites)", 10
s_all_ok_len = 34
text_end:
if_abi darwin_a64
    align 0x4000
else
    align 0x1000
end
file_end:

region bss, address=file_end
bss_start:
    n_fail:     reserve u64, align=8
    test_arena: reserve u8[ARENA_BYTES], align=16
bss_end:
end
