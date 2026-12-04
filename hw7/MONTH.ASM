; Calendar arithmetic. CALCODE is shared with DISPLAY. Year: 1900..2099.
DATASEG SEGMENT PARA PUBLIC 'DATA'
    monthDays db 31,28,31,30,31,30,31,31,30,31,30,31
DATASEG ENDS

CALCODE SEGMENT PARA PUBLIC 'CODE'
    ASSUME CS:CALCODE, DS:DATASEG
    PUBLIC MonthInfo

; AX = year, BX = month (1..12). Returns AX = first weekday (Sun = 0),
; BX = month length. CX, DX, SI, DI are scratch registers.
MonthInfo PROC NEAR
    sub ax,1900
    mov si,ax
    inc si                       ; Jan 1, 1900 was Monday
    xor di,di                    ; current year's leap-day adjustment
    or ax,ax
    jz MonthSetup                ; 1900 was a common year
    test al,3
    jnz EarlierLeaps
    inc di                       ; includes the year 2000
EarlierLeaps:
    add ax,3
    mov cl,2
    shr ax,cl
    dec ax                       ; preceding leap years, excluding 1900
    add si,ax

MonthSetup:
    dec bx                       ; zero-based month
    xor ax,ax
    mov al,monthDays[bx]
    cmp bx,1
    jne OtherMonth
    add ax,di                    ; length of February
OtherMonth:
    mov cx,ax                    ; save month length
    cmp bx,1
    jbe SumMonths
    add si,di                    ; leap February has already passed
SumMonths:
    or bx,bx
    jz Weekday
    dec bx
    mov al,monthDays[bx]         ; AH is still zero
    add si,ax
    jmp short SumMonths
Weekday:
    mov ax,si
    xor dx,dx
    mov bx,7
    div bx
    mov ax,dx
    mov bx,cx
    ret
MonthInfo ENDP
CALCODE ENDS
END
