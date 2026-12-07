    .text

    # Forward the existing YYC arguments plus its frame pointer. Keep both the
    # incoming fifth argument and the sixth argument in our own Win64 call area.
    .macro capture_frame entry, target
    .globl \entry
    .def \entry; .scl 2; .type 32; .endef
    .seh_proc \entry
\entry:
    subq $56, %rsp
    .seh_stackalloc 56
    .seh_endprologue
    movq 96(%rsp), %r10
    movq %r10, 32(%rsp)
    movq %rbp, 40(%rsp)
    call \target
    addq $56, %rsp
    ret
    .seh_endproc
    .endm

    capture_frame qol_capture_machine, qol_fuel_particle
    capture_frame qol_fund_spawn, qol_fuel_spawn
