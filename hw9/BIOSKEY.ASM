; 8086 DOS EXE: echo keys until either Shift is pressed.
stackseg segment stack
    dw 128 dup (?)
stackseg ends

code segment
    assume cs:code, ss:stackseg
start:
    push ds                 ; initial DS = PSP, PSP:0000 contains INT 20h
    xor ax, ax
    push ax
    mov ah, 0Fh
    int 10h                 ; BH = active video page
    mov bl, 07h

poll:
    mov ah, 02h
    int 16h
    test al, 03h            ; bit 0 = right Shift, bit 1 = left Shift
    jnz done
    mov ah, 01h
    int 16h                 ; never block while waiting for Shift
    jz poll
    mov ah, 00h
    int 16h
    or al, al               ; skip keys with no ASCII character
    jz poll
    cmp al, 0Dh
    je enter_key
    call putchar
    jmp poll
enter_key:
    call newline
    jmp poll
done:
    call newline
    retf                    ; return to PSP:0000

newline proc near
    mov al, 0Dh
    call putchar
    mov al, 0Ah
    call putchar
    ret
newline endp

putchar proc near
    mov ah, 0Eh
    int 10h
    ret
putchar endp
code ends
end start
