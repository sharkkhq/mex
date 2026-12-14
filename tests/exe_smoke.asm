// tests/exe_smoke.asm — Dual-Arch Freestanding EXE1 Smoke Binary importing all MEX modules

import "std/mem.asm" as smem
import "std/hash/crc32c.asm" as crc32c
import "std/crypto/blake3.asm" as blake3
import "mex/mex.asm" as mex
import "mex/mex_mat.asm" as mmat
import "mex/mex_filter.asm" as mflt
import "mex/mex_text.asm" as mtxt

export _start

region rodata, alloc, align=16
    smoke_mex: byte "mex 1", 10, "units m", 10, "coords y-up right-handed", 10, "material smoke", 10, "    roughness 0.5", 10, "end", 10
    smoke_mex_len = 76
    emit crc32c.rodata
    emit mtxt.rodata
end

region bss, write, nobits, align=16
    smoke_scratch: reserve u8[262144]
    smoke_out:     reserve u8[4096]
    smoke_flt:     reserve u8[64]
end

region text, exec, align=16
_start:
    do
        let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, a4 @ abi.arg4, a5 @ abi.arg5
        let r0 @ abi.ret0, r1 @ abi.ret1
        let s_sz @ abi.s0
        frame save abi.lr, abi.s0, align 16
            // Compile .mex text -> .mexb
            addr @a0, smoke_mex
            movi @a1, smoke_mex_len
            addr @a2, smoke_scratch
            movi @a3, 262144
            addr @a4, smoke_out
            movi @a5, 4096
            invoke mtxt.mex_text_compile_to_mexb
            s_sz := r0

            if r1:32 == 0 then
                // Validate .mexb
                addr @a0, smoke_out
                a1 := s_sz
                addr @a2, smoke_scratch
                movi @a3, 16384
                invoke mex.mex_validate_mexb

                // Exercise mex_filter
                movi @a0, mex.MEX_SEC_VPOS
                addr @a1, smoke_out
                movi @a2, 64
                addr @a3, smoke_flt
                movi @a4, 64
                invoke mflt.mex_filter_encode
            end
        end
        ret
    end
    emit smem.text
    emit crc32c.text
    emit blake3.text
    emit mex.text
    emit mmat.text
    emit mflt.text
    emit mtxt.text
end
