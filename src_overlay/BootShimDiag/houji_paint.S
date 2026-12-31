/*
 * Diagnostic BootShim for Xiaomi 14 (houji) bring-up.
 *
 * Paint-stage indicator: fills the ABL splash framebuffer area with a solid
 * color at each milestone, so a hard-hanging bring-up can be located with the
 * naked eye:
 *
 *   WHITE -> bootshim entered (ABL jumped here successfully)
 *   GREEN -> 4MB UEFI FD copy to UEFI_BASE finished
 *   RED   -> about to branch into the UEFI FD (hang after this = inside UEFI)
 *
 * The stock header layout is preserved (base@0x08, size@0x10, 'ARMd'@0x38)
 * so existing tooling keeps working. Position-independent; x0 (ABL FDT
 * handoff pointer) is preserved; this shim never returns.
 *
 * Assumption (same as the stock shim): ABL jumps here with MMU and caches
 * off, so plain stp writes land in DDR and the display engine sees them.
 */

#ifndef UEFI_BASE
#error "UEFI_BASE must be defined via -DUEFI_BASE (from device json bootshim.uefi_base)"
#endif
#ifndef UEFI_SIZE
#error "UEFI_SIZE must be defined via -DUEFI_SIZE (from device json bootshim.uefi_size)"
#endif

.section .text
.global _start

_start:
    adr     x1, fd_data
    b       stage1

.org 0x08
    .word UEFI_BASE           /* UEFI_BASE (stock header layout, json-driven) */
.org 0x10
    .word UEFI_SIZE           /* UEFI_SIZE (stock header layout, json-driven) */
.org 0x38
    .ascii "ARMd"             /* stock magic */

.org 0x40
stage1:
    /* paint WHITE over [0xFC400000, 0xFF000000) */
    movz    x2, #0xFC40, lsl #16
    movz    x3, #0xFF00, lsl #16
    movz    x10, #0xFFFF
    movk    x10, #0xFFFF, lsl #16
    bl      paint

    /* copy UEFI_SIZE bytes: [fd_data] -> UEFI_BASE */
    ldr     x5, =UEFI_BASE
    ldr     x6, =UEFI_SIZE
    mov     x4, x1
copy_loop:
    ldp     x2, x3, [x4], #16
    stp     x2, x3, [x5], #16
    subs    x6, x6, #16
    b.ne    copy_loop

    /* paint GREEN */
    movz    x2, #0xFC40, lsl #16
    movz    x3, #0xFF00, lsl #16
    movz    x10, #0xFF00
    movk    x10, #0xFF00, lsl #16
    bl      paint

    /* paint RED (jumping into UEFI now) */
    movz    x2, #0xFC40, lsl #16
    movz    x3, #0xFF00, lsl #16
    movz    x10, #0x0000
    movk    x10, #0xFFFF, lsl #16
    bl      paint

    ldr     x5, =UEFI_BASE
    br      x5

paint:
    stp     x10, x10, [x2], #16
    cmp     x2, x3
    b.lo    paint
    ret

.balign 16
fd_data:
