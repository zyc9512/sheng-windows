// v1.0.3 sheng 16GB BdsDxe, PE RVAs 0x16700..0x167b7.
// Keep original default calculation and WinPE fast path. Instead of matching
// labels from a cfg, find the Windows EFI path used by the SGVR check.
.text
.global start
start:
    ldr w20, [sp, #0x300]
    cmp w19, #1
    mov w22, wzr
    mov w28, w19
    ccmp w20, #3, #0, hi
    cset w23, eq
    add x19, sp, #0x300
    mov w21, wzr
loop:
    cmp w21, w28
    b.hs finish
    ldr w8, [x19]
    cbnz w8, next
    add x0, x19, #0x144
    ldrb w8, [x0]
    cmp w8, #0x5c
    cinc x0, x0, eq
    adr x1, winpath
    bl strcaseeq
    cbnz w0, found
next:
    add x19, x19, #0x1c8
    add w21, w21, #1
    b loop
found:
    mov w23, w21
    mov w22, #1
finish:
    .org 0xb0
    // Original: cset w19, ne (1 for the existing automatic WinPE case).
    csinc w19, w22, wzr, eq
