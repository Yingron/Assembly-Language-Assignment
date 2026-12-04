.8086

data segment
    years   db '1975','1976','1977','1978','1979','1980','1981'
            db '1982','1983','1984','1985','1986','1987','1988'
            db '1989','1990','1991','1992','1993','1994','1995'
    YEAR_COUNT equ ($ - years) / 4

    incomes dd 16,22,382,1356,2390,8000,16000,24486,50065,97479,140417
            dd 197514,345980,590827,803530,1183000,1843000,2759000
            dd 3753000,4649000,5937000
    staff   dw 3,7,9,13,28,38,130,220,476,778,1001,1442,2258,2793
            dw 4037,5635,8226,11542,14430,15257,17800
data ends

table segment
    rows db YEAR_COUNT dup ('year summ ne ?? ')
    ROW_BYTES equ ($ - rows) / YEAR_COUNT
table ends

stackseg segment para stack 'STACK'
    dw 64 dup (?)
stackseg ends

code segment para public 'CODE'
    assume cs:code, ds:data, es:table
    extrn PrintTable:near

start:
    mov ax,data
    mov ds,ax
    mov ax,table
    mov es,ax

    xor si,si                   ; byte index into years and incomes
    xor bx,bx                   ; byte index into staff
    mov di,offset rows
    mov cx,YEAR_COUNT
FillRow:
    mov ax,word ptr years[si]
    mov es:[di],ax
    mov ax,word ptr years[si+2]
    mov es:[di+2],ax

    mov ax,word ptr incomes[si]
    mov dx,word ptr incomes[si+2]
    mov es:[di+5],ax
    mov es:[di+7],dx
    mov bp,staff[bx]
    mov es:[di+10],bp
    div bp                      ; DX:AX / staff, integer quotient in AX
    mov es:[di+13],ax

    add si,4
    add bx,2
    add di,ROW_BYTES
    loop FillRow

    mov ax,table
    mov ds,ax
    assume ds:table
    mov si,offset rows
    mov cx,YEAR_COUNT
    call PrintTable
    mov ax,4C00h
    int 21h
code ends
end start
