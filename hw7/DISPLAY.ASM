; Month heading, weekday columns and decimal output.
DATASEG SEGMENT PARA PUBLIC 'DATA'
    crlfText db 13,10,'$'
    heading  db 'Su Mo Tu We Th Fr Sa',13,10,'$'
    spaces   db '   $'
    names    dw OFFSET jan, OFFSET feb, OFFSET mar, OFFSET apr
             dw OFFSET may, OFFSET jun, OFFSET jul, OFFSET aug
             dw OFFSET sep, OFFSET octo, OFFSET nov, OFFSET decem
    jan      db 'January$'
    feb      db 'February$'
    mar      db 'March$'
    apr      db 'April$'
    may      db 'May$'
    jun      db 'June$'
    jul      db 'July$'
    aug      db 'August$'
    sep      db 'September$'
    octo     db 'October$'
    nov      db 'November$'
    decem    db 'December$'
DATASEG ENDS

CALCODE SEGMENT PARA PUBLIC 'CODE'
    ASSUME CS:CALCODE, DS:DATASEG
    PUBLIC PrintCalendar
    EXTRN MonthInfo:NEAR

; Caller pushes year, then month. BP+2 = return IP, BP+4 = return CS.
PrintCalendar PROC FAR
    push bp
    mov bp,sp
    mov ax,[bp+8]
    call PrintUnsigned
    mov dx,OFFSET spaces
    call PrintString
    mov bx,[bp+6]
    dec bx
    shl bx,1
    mov dx,names[bx]
    call PrintString
    mov dx,OFFSET crlfText
    call PrintString
    mov dx,OFFSET heading
    call PrintString

    mov ax,[bp+8]
    mov bx,[bp+6]
    call MonthInfo
    mov di,ax                    ; current column (Sun = 0)
    mov cx,bx                    ; number of days left
    mov si,di
Indent:
    or si,si
    jz FirstDay
    mov dx,OFFSET spaces
    call PrintString
    dec si
    jmp short Indent
FirstDay:
    mov si,1
PrintDay:
    cmp si,10
    jae PrintNumber
    mov dl,' '
    call PrintChar
PrintNumber:
    mov ax,si
    call PrintUnsigned
    inc si
    inc di
    dec cx
    jz LastDay
    cmp di,7
    je NextWeek
    mov dl,' '
    call PrintChar
    jmp short PrintDay
NextWeek:
    mov dx,OFFSET crlfText
    call PrintString
    xor di,di
    jmp short PrintDay
LastDay:
    mov dx,OFFSET crlfText
    call PrintString
    pop bp
    retf 4                       ; pop IP, CS and discard month, year
PrintCalendar ENDP

; AX = unsigned integer. Keep BX and CX for the calendar loop.
PrintUnsigned PROC NEAR
    push bx
    push cx
    xor cx,cx
    mov bx,10
SplitDigits:
    xor dx,dx
    div bx
    push dx
    inc cx
    or ax,ax
    jnz SplitDigits
WriteDigits:
    pop dx
    add dl,'0'
    call PrintChar
    loop WriteDigits
    pop cx
    pop bx
    ret
PrintUnsigned ENDP

PrintString PROC NEAR
    mov ah,09h
    int 21h
    ret
PrintString ENDP

PrintChar PROC NEAR
    mov ah,02h
    int 21h
    ret
PrintChar ENDP
CALCODE ENDS
END
