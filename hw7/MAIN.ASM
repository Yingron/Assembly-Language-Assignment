; Keyboard input and program entry. Assemble each .ASM separately.
STACKSEG SEGMENT PARA STACK 'STACK'
    dw 128 dup (?)
STACKSEG ENDS

DATASEG SEGMENT PARA PUBLIC 'DATA'
    yearPrompt  db 'Please input year (1900-2099): $'
    monthPrompt db 'Please input month (1-12): $'
    invalid     db 'Invalid input. Try again.',13,10,'$'
    blankLine   db 13,10,'$'
    lineBuf     db 80,0,80 dup (?)
DATASEG ENDS

; Expands once per input field. Each expansion gets its own retry labels.
READ_RANGE MACRO prompt,lowBound,highBound
    LOCAL retry,bad,accepted
retry:
    mov dx,OFFSET prompt
    call ReadDecimal
    jc bad
    cmp ax,lowBound
    jb bad
    cmp ax,highBound
    jbe accepted
bad:
    mov dx,OFFSET invalid
    mov ah,09h
    int 21h
    jmp short retry
accepted:
ENDM

CALCODE SEGMENT PARA PUBLIC 'CODE'
    EXTRN PrintCalendar:FAR
CALCODE ENDS

MAINCODE SEGMENT PARA PUBLIC 'CODE'
    ASSUME CS:MAINCODE, DS:DATASEG
Start:
    mov ax,DATASEG
    mov ds,ax
    READ_RANGE yearPrompt,1900,2099
    push ax                      ; first argument: year
    READ_RANGE monthPrompt,1,12
    push ax                      ; second argument: month
    mov dx,OFFSET blankLine
    mov ah,09h
    int 21h
    call PrintCalendar
    mov ax,4C00h
    int 21h

; DS:DX = prompt. Returns AX = value, CF = 0, or CF = 1 on invalid input.
ReadDecimal PROC NEAR
    mov ah,09h
    int 21h
    mov BYTE PTR lineBuf[1],0
    mov dx,OFFSET lineBuf
    mov ah,0Ah
    int 21h
    mov dl,10                    ; buffered input has already echoed CR
    mov ah,02h
    int 21h
    xor cx,cx
    mov cl,lineBuf[1]
    jcxz BadNumber
    cmp cl,4                     ; at most four digits fit this input format
    ja BadNumber
    xor ax,ax
    mov bx,10
    mov si,OFFSET lineBuf+2
NextDigit:
    mov dl,[si]
    sub dl,'0'
    cmp dl,9
    ja BadNumber
    xor dh,dh
    push dx
    mul bx
    pop dx
    add ax,dx
    inc si
    loop NextDigit
    clc
    ret
BadNumber:
    stc
    ret
ReadDecimal ENDP
MAINCODE ENDS
END Start
