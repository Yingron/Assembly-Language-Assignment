; PulseVM - generative four-part music in one 8086 DOS .COM.
; Assemble with MASM 5.x. The uninitialized buffers follow the file image.
cseg segment para public 'CODE'
assume cs:cseg, ds:cseg
.8086
org 100h
start:  jmp boot

; All instructions are one byte plus the listed operands.
STOP    equ 0
MODE    equ 1       ; mode 0 = major, 1 = natural minor
VOICE   equ 2       ; voice number (0..3), waveform (0..3)
MOTIF   equ 3       ; generate eight scale offsets from the current RNG
ROOT    equ 4       ; current chord degree (0..6)
BAR     equ 5       ; emit eight time steps, bit 0 reverses motif order
VARY    equ 6       ; mutate two inner positions of the motif
REPEATN equ 7       ; count (1..255); one loop level
AGAIN   equ 8       ; jump back or exit the loop
DIVISOR equ 65
stepSamples dw 4589 ; samples per eighth note; 120 BPM by default
MAXSTEP equ 128
scoreFile db 'SCORE.BIN',0
tempo db 120
inputTheme db 8 dup (0)
score db MODE,1, VOICE,0,0, VOICE,1,2, VOICE,2,1, VOICE,3,3
      db MOTIF, REPEATN,2
      db ROOT,0, BAR,0, ROOT,5, BAR,1
      db ROOT,3, BAR,0, ROOT,4, BAR,1, VARY, AGAIN, STOP
scoreEnd label byte

majorScale db 0,2,4,5,7,9,11
minorScale db 0,2,3,5,7,8,10
; C2 through B5. Increments are round(65536 * frequency / PIT rate).
incTable dw 234,247,262,278,294,312,330,350,371,393,416,441
         dw 467,495,524,555,588,623,660,700,741,785,832,882
         dw 934,990,1048,1111,1177,1247,1321,1399,1483,1571,1664,1763
         dw 1868,1979,2097,2222,2354,2494,2642,2799,2965,3142,3329,3526
; The four signed, zero-centered wave tables contain 32 points each.
waves db 0,2,3,4,6,7,7,8,8,8,7,7,6,4,3,2,0,-2,-3,-4,-6,-7,-7,-8,-8,-8,-7,-7,-6,-4,-3,-2
      db 0,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,-4,-4,-4,-4,-4,-4,-4,-4,-4,-4,-4,-4,-4,-4,-4,-4
      db 0,0,1,1,1,2,2,2,3,3,3,4,4,4,5,5,-5,-5,-4,-4,-4,-3,-3,-3,-2,-2,-2,-1,-1,-1,0,0
      db 0,1,2,2,3,4,5,5,6,5,5,4,3,2,2,1,0,-1,-1,-2,-3,-4,-4,-5,-6,-5,-4,-4,-3,-2,-2,-1
arp db 0,2,4,2,0,4,2,4
banner db 'PulseVM | 4 voices | Esc stops',13,10,'$'
themeLine db 'Theme (scale degrees): '
themeText db 8 dup ('.'),13,10,'$'
usage db 'Use: PULSE [0..65535] [/W]',13,10,'$'
badScore db 'Invalid score',13,10,'$'
fileError db 'WAV write failed',13,10,'$'
wavName db 'PULSE.WAV',0
comName db 'PULSE.COM',0
wavHeader db 'RIFF'
riffSize dd 0
          db 'WAVEfmt '
          dd 16
          dw 1,1
          dd 18357,18357
          dw 1,8
          db 'data'
dataSize dd 0

boot:
    cld
    push cs
    pop ds
    ; LINK 3.x emits an MZ file. DS:100h contains the complete flat image.
    ; ES is the PSP: it equals CS only when DOS has loaded the actual .COM.
    mov ax,es
    mov bx,cs
    cmp ax,bx
    je flatProgram
    mov dx,offset comName
    xor cx,cx
    mov ah,3ch
    int 21h
    jc imageError
    mov bx,ax
    mov dx,offset start
    mov cx,scratch-start
    mov ah,40h
    int 21h
    jc imageError
    cmp ax,cx
    jne imageError
    mov ah,3eh
    int 21h
    jc imageError
    mov ax,4c00h
    int 21h
imageError:
    mov ax,4c01h
    int 21h
flatProgram:
    push cs
    pop es
    ; DOS does not guarantee that the storage above the COM file is zero.
    mov di,offset scratch
    mov cx,offset endScratch-offset scratch
    xor ax,ax
    rep stosb
    mov rng,42
    call parseArgs
    jnc compose
    mov dx,offset usage
    jmp fail
compose:
    cmp fromGUI,0
    je interpret
    call readSettings
    jc invalidScore
interpret:
    call runVM
    jnc ready
invalidScore:
    mov dx,offset badScore
    jmp fail
ready:
    mov ax,offset notes
    mov readPos,ax
    cmp exportWav,0
    je realtime
    cmp fromGUI,0
    je exportNow
    mov dx,offset themeLine
    mov ah,9
    int 21h
exportNow:
    call writeWav
    jnc success
    mov dx,offset fileError
fail:
    mov ah,9
    int 21h
    mov ax,4c01h
    int 21h
realtime:
    mov dx,offset banner
    mov ah,9
    int 21h
    mov dx,offset themeLine
    mov ah,9
    int 21h
    call attach
listen:
    cmp finished,0
    jne stopSound
    mov ah,1
    int 16h
    jz idle
    xor ah,ah
    int 16h
    cmp al,27
    je stopSound
idle:
    sti
    hlt
    jmp listen
stopSound:
    call detach
success:
    mov ax,4c00h
    int 21h

; The optional seed, /G (window settings) and /W (WAV) may appear in any order.
parseArgs proc near
    mov si,81h
    xor cx,cx
    mov cl,ds:[80h]
argNext:
    jcxz argsOK
    lodsb
    dec cx
    cmp al,' '
    je argNext
    cmp al,'/'
    je wavFlag
    cmp seedSeen,0
    jne argsBad
    inc seedSeen
    xor bx,bx
digitLoop:
    sub al,'0'
    cmp al,9
    ja argsBad
    xor ah,ah
    xchg ax,bx
    mov dx,10
    mul dx
    or dx,dx
    jnz argsBad
    add bx,ax
    jc argsBad
    jcxz gotSeed
    lodsb
    dec cx
    cmp al,' '
    jne digitLoop
gotSeed:
    mov rng,bx
    jmp argNext
wavFlag:
    jcxz argsBad
    lodsb
    dec cx
    or al,20h
    cmp al,'g'
    jne checkW
    mov fromGUI,1
    jmp flagEnd
checkW:
    cmp al,'w'
    jne argsBad
    mov exportWav,1
flagEnd:
    jcxz argsOK
    cmp byte ptr [si],' '
    je argNext
argsBad:
    stc
    ret
argsOK:
    clc
    ret
parseArgs endp

; The window sends a tempo, eight theme characters and a VM program.
readSettings proc near
    mov dx,offset scoreFile
    mov ax,3d00h
    int 21h
    jc settingsBad
    mov bx,ax
    mov dx,offset tempo
    mov cx,scoreEnd-tempo+1
    mov ah,3fh
    int 21h
    pushf
    push ax
    mov ah,3eh
    int 21h
    pop ax
    popf
    jc settingsBad
    cmp ax,scoreEnd-tempo
    jne settingsBad
    xor bx,bx
    mov bl,tempo
    cmp bl,60
    jb settingsBad
    cmp bl,200
    ja settingsBad
    mov ax,6736h         ; 0008:6736h = 550710 = WAV rate * 30
    mov dx,8
    mov cx,bx
    shr cx,1
    add ax,cx
    div bx
    mov stepSamples,ax
    clc
    ret
settingsBad:
    stc
    ret
readSettings endp

; Return a pseudo-random byte in AL, preserving the interpreter's SI.
randomByte proc near
    mov ax,rng
    mov dx,25173
    mul dx
    add ax,13849
    mov rng,ax
    mov al,ah
    ret
randomByte endp

runVM proc near
    mov si,offset score
    mov writePos,offset notes
    mov scalePtr,offset minorScale
    mov cx,4
    mov di,offset timbre
    mov ax,offset waves
    rep stosw
dispatch:
    cmp si,offset scoreEnd
    jae vmBad
    lodsb
    cmp al,AGAIN
    ja vmBad
    xor ah,ah
    mov bx,ax
    shl bx,1
    jmp word ptr handlers[bx]
vmBad:
    stc
    ret
vmDone:
    cmp writePos,offset notes
    je vmBad
    cmp loops,0
    jne vmBad
    clc
    ret
handlers dw vmDone,setMode,setVoice,newMotif,setRoot,emitBar,mutate,loopStart,loopEnd
setMode:
    call operand
    cmp al,1
    ja vmBad
    mov bx,offset majorScale
    or al,al
    jz modeReady
    mov bx,offset minorScale
modeReady:
    mov scalePtr,bx
    jmp dispatch
setVoice:
    call operand
    cmp al,3
    ja vmBad
    xor ah,ah
    mov bx,ax
    shl bx,1
    call operand
    cmp al,3
    ja vmBad
    mov cl,5
    shl ax,cl
    add ax,offset waves
    mov timbre[bx],ax
    jmp dispatch
newMotif:
    call randomByte
    or al,57h                 ; strong beats and at least one weak beat
    mov rhythm,al
    xor di,di
    xor bx,bx
motifNote:
    mov melody[di],bl
    call randomByte
    and ax,3
    dec ax
    add bx,ax
    cmp bx,7
    jbe inRange
    mov bx,3
inRange:
    inc di
    cmp di,8
    jb motifNote
    cmp inputTheme,0
    je showMotif
    xor di,di
    mov dl,1
    mov rhythm,0
manualNote:
    mov al,inputTheme[di]
    cmp al,'.'
    je skipRest
    sub al,'1'
    cmp al,7
    jbe validDegree
    jmp vmBad
validDegree:
    mov melody[di],al
    or rhythm,dl
skipRest:
    shl dl,1
    inc di
    cmp di,8
    jb manualNote
showMotif:
    ; Display the generated phrase before timed playback starts.
    xor di,di
    mov dl,rhythm
describeNote:
    mov al,'.'
    test dl,1
    jz putDegree
    mov al,melody[di]
    add al,'1'
putDegree:
    mov themeText[di],al
    shr dl,1
    inc di
    cmp di,8
    jb describeNote
    jmp dispatch
setRoot:
    call operand
    cmp al,6
    jbe rootOK
    jmp vmBad
rootOK:
    mov rootNote,al
    jmp dispatch
emitBar:
    call operand
    cmp al,1
    jbe styleOK
    jmp vmBad
styleOK:
    mov reverse,al
    mov beat,0
nextBeat:
    cmp writePos,offset notes+MAXSTEP*16
    jb enoughSpace
    jmp vmBad
enoughSpace:
    call makeBeat
    inc beat
    cmp beat,8
    jb nextBeat
    jmp dispatch
mutate:
    mov cx,2
changeNote:
    call randomByte
    and ax,3
    inc ax
    mov bx,ax
    call randomByte
    and al,7
    mov melody[bx],al
    loop changeNote
    jmp dispatch
loopStart:
    call operand
    or al,al
    jz loopInvalid
    cmp loops,0
    jne loopInvalid
    mov loops,al
    mov loopPC,si
    jmp dispatch
loopEnd:
    cmp loops,0
    je loopInvalid
    dec loops
    jz loopOver
    mov si,loopPC
loopOver:
    jmp dispatch
loopInvalid:
    jmp vmBad
; Unwind this one call on a missing operand so vmBad returns to the caller.
operand:
    cmp si,offset scoreEnd
    jb readOperand
    pop ax
    jmp vmBad
readOperand:
    lodsb
    xor ah,ah
    ret
runVM endp

; Convert a diatonic degree to a phase increment. AL includes octave offsets.
emitPitch proc near
    add al,rootNote
    xor ah,ah
    mov bl,7
    div bl
    mov dl,ah
    mov bl,12
    mul bl
    mov bx,scalePtr
    push ax
    mov al,dl
    xlat
    xor ah,ah
    pop bx
    add bx,ax
    shl bx,1
    mov ax,incTable[bx]
    stosw
    ret
emitPitch endp

; Four simultaneous tracks: motif, arpeggio, offbeat harmony, bass.
makeBeat proc near
    mov di,writePos
    xor bx,bx
    mov bl,beat
    cmp reverse,0
    je leadIndex
    xor bl,7
leadIndex:
    mov cl,bl
    mov al,1
    shl al,cl
    test rhythm,al
    jnz soundLead
    xor ax,ax
    stosw
    jmp arpeggiate
soundLead:
    mov al,melody[bx]
    add al,14
    call emitPitch
arpeggiate:
    mov bl,beat
    xor bh,bh
    mov al,arp[bx]
    add al,7
    call emitPitch
    test beat,1
    jz harmonyRest
    mov al,9
    call emitPitch
    jmp bassNote
harmonyRest:
    xor ax,ax
    stosw
bassNote:
    xor al,al
    test beat,4
    jz bassRoot
    mov al,4
bassRoot:
    call emitPitch
    push si
    mov si,offset timbre
    mov cx,4
    rep movsw
    pop si
    mov writePos,di
    ret
makeBeat endp

; One synthesized sample in AL, centered at 32. CF marks end of piece.
; Both the speaker driver and WAV writer call this exact routine.
sample proc near
    cmp remaining,0
    jne mixVoices
    mov si,readPos
    cmp si,writePos
    jb nextEvent
    stc
    ret
nextEvent:
    mov di,offset voices
    mov cx,8
    rep movsw
    mov readPos,si
    mov ax,stepSamples
    mov remaining,ax
mixVoices:
    xor si,si
    mov dl,32
voiceLoop:
    mov ax,voices[si]
    or ax,ax
    jz advanceVoice
    add phases[si],ax
    mov bx,liveTimbre[si]
    mov al,byte ptr phases[si+1]
    mov cl,3
    shr al,cl
    xlat
    add dl,al
advanceVoice:
    add si,2
    cmp si,8
    jb voiceLoop
    ; Short linear attack and release avoid clicks at event boundaries.
    mov ax,remaining
    cmp ax,32
    jb ramp
    sub ax,stepSamples
    neg ax
    cmp ax,32
    jae fullVolume
ramp:
    mov bl,al
    mov al,dl
    sub al,32
    imul bl
    mov cl,5
    sar ax,cl
    add al,32
    jmp sampleDone
fullVolume:
    mov al,dl
sampleDone:
    dec remaining
    clc
    ret
sample endp

; Channel 0 schedules samples. Channel 2 receives PWM pulse widths.
attach proc near
    mov ax,3508h
    int 21h
    mov word ptr oldIRQ,bx
    mov word ptr oldIRQ+2,es
    push cs
    pop es
    mov dx,offset irq0
    mov ax,2508h
    int 21h
    cli
    in al,61h
    mov saved61,al
    mov al,90h
    out 43h,al
    mov al,32
    out 42h,al
    in al,61h
    or al,3
    out 61h,al
    mov al,34h
    out 43h,al
    mov al,DIVISOR
    out 40h,al
    xor al,al
    out 40h,al
    sti
    ret
attach endp

irq0 proc far
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push ds
    push es
    push cs
    pop ds
    push cs
    pop es
    cld
    call sample
    jnc pulseOut
    mov finished,1
    mov al,32
pulseOut:
    out 42h,al
    add biosPhase,DIVISOR
    jc chainBIOS
    mov al,20h
    out 20h,al
    clc
    jmp short irqExit
chainBIOS:
    stc
irqExit:
    pop es
    pop ds
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    jc biosTick
    iret
biosTick:
    jmp dword ptr cs:oldIRQ
irq0 endp

detach proc near
    cli
    mov al,36h
    out 43h,al
    xor al,al
    out 40h,al
    out 40h,al
    in al,61h
    and al,0fch
    out 61h,al
    mov al,0b6h
    out 43h,al
    xor al,al
    out 42h,al
    out 42h,al
    mov al,saved61
    out 61h,al
    ; Restore vector and timer atomically before allowing the next IRQ.
    xor ax,ax
    mov es,ax
    mov ax,word ptr oldIRQ
    mov es:[20h],ax
    mov ax,word ptr oldIRQ+2
    mov es:[22h],ax
    sti
    push cs
    pop es
    ret
detach endp

writeWav proc near
    mov ax,writePos
    sub ax,offset notes
    mov cl,4
    shr ax,cl
    mov bx,stepSamples
    mul bx
    mov word ptr dataSize,ax
    mov word ptr dataSize+2,dx
    add ax,36
    adc dx,0
    mov word ptr riffSize,ax
    mov word ptr riffSize+2,dx
    mov dx,offset wavName
    xor cx,cx
    mov ah,3ch
    int 21h
    jc wavAbort
    mov handle,ax
    mov dx,offset wavHeader
    mov cx,44
    call diskWrite
    jc wavCloseBad
fillBlock:
    mov bp,offset pcmBlock
fillByte:
    call sample
    jc flushLast
    shl al,1
    shl al,1
    mov [bp+0],al
    inc bp
    cmp bp,offset pcmBlock+1024
    jb fillByte
    mov dx,offset pcmBlock
    mov cx,1024
    call diskWrite
    jnc fillBlock
    jmp wavCloseBad
flushLast:
    mov cx,bp
    sub cx,offset pcmBlock
    jz wavClose
    mov dx,offset pcmBlock
    call diskWrite
    jc wavCloseBad
wavClose:
    mov bx,handle
    mov ah,3eh
    int 21h
    ret
wavCloseBad:
    mov bx,handle
    mov ah,3eh
    int 21h
wavAbort:
    stc
    ret
diskWrite:
    mov bx,handle
    mov ah,40h
    int 21h
    jc diskBad
    cmp ax,cx
    jne diskBad
    clc
    ret
diskBad:
    stc
    ret
writeWav endp

; BSS: cleared on startup; it occupies DOS memory only.
scratch label byte
rng dw ?
seedSeen db ?
exportWav db ?
fromGUI db ?
melody db 8 dup (?)
rhythm db ?
rootNote db ?
reverse db ?
beat db ?
loops db ?
loopPC dw ?
scalePtr dw ?
timbre dw 4 dup (?)
voices dw 4 dup (?)
liveTimbre dw 4 dup (?)
phases dw 4 dup (?)
remaining dw ?
writePos dw ?
readPos dw ?
oldIRQ dd ?
biosPhase dw ?
saved61 db ?
finished db ?
handle dw ?
notes dw MAXSTEP*8 dup (?)
pcmBlock db 1024 dup (?)
endScratch label byte
cseg ends
end start
