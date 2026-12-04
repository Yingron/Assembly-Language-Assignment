.8086

RED       equ 0Ch               ; bright red on black
LINE_SIZE equ 80 * 2            ; bytes per screen row
COL_STEP  equ 20 * 2            ; bytes between the four columns

code segment para public 'CODE'
    assume cs:code
    public PrintTable

; DS:SI = first 16-byte table record, CX = number of records.
PrintTable proc near
    mov ax,0003h                ; clear the screen in 80x25 color text mode
    int 10h
    mov ax,0B800h
    mov es,ax
    cld
    mov bx,LINE_SIZE + 5 * 2    ; first year at row 1, column 5 (zero-based)
NextRow:
    mov di,bx
    mov ah,RED
    push cx
    mov cx,4
CopyYear:
    lodsb
    stosw
    loop CopyYear
    pop cx
    inc si                      ; skip the space after the year

    lodsw                       ; income: low word followed by high word
    mov dx,[si]
    add si,3                    ; skip the high word and its following space
    lea di,[bx+COL_STEP]
    call WriteUnsigned

    lodsw                       ; employee count
    inc si
    xor dx,dx
    lea di,[bx+2*COL_STEP]
    call WriteUnsigned

    lodsw                       ; average income
    inc si                      ; next record begins after the final space
    xor dx,dx
    lea di,[bx+3*COL_STEP]
    call WriteUnsigned

    add bx,LINE_SIZE
    loop NextRow

    mov dx,1700h                ; DOS prompt below the table, row 23
    xor bh,bh
    mov ah,02h
    int 10h
    ret
PrintTable endp

; Write unsigned DX:AX in decimal to ES:DI. Preserve BX, CX, SI and BP.
WriteUnsigned proc near
    push bx
    push cx
    push bp
    mov bx,10
    xor cx,cx
NextDigit:
    mov bp,ax                   ; keep the low word for the second division
    mov ax,dx
    xor dx,dx
    div bx                      ; AX = high quotient, DX = remainder (0..9)
    xchg ax,bp                  ; BP = high quotient, AX = original low word
    div bx                      ; DX:AX / 10 now fits in a word
    push dx                     ; save decimal digit in reverse order
    inc cx
    mov dx,bp                   ; DX:AX = full 32-bit quotient
    or bp,ax
    jnz NextDigit
WriteDigit:
    pop ax
    add al,'0'
    mov ah,RED
    stosw
    loop WriteDigit
    pop bp
    pop cx
    pop bx
    ret
WriteUnsigned endp
code ends
end
