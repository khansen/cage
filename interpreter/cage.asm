IDEAL
P386N
MODEL FLAT
STACK 1000h
jumps
dataseg

include         "font.inc"

jump_table      dd GET_ITEM
                dd DROP_ITEM
                dd PRINT
                dd LOAD_SCRIPT
                dd SHOW_PIC
                dd PLAY_SND
                dd RESET_FLAG
                dd SET_FLAG
                dd TOGGLE_FLAG
                dd SET_VAR
                dd INC_VAR
                dd DEC_VAR
                dd ADD_VAR
                dd SUB_VAR
                dd MUL_VAR
                dd DIV_VAR
                dd IF_COORDS
                dd IF_HAS
                dd IF_SET
                dd IF_EQUAL
                dd IF_GREATER
                dd IF_LESS
                dd ELSE_
                dd ENDIF_
                dd FADE_OUT
                dd EXIT

num_args        db 2,2,2,2,2,2,2,2,2,4,2,2,4,4,4,4
                db 8,2,2,4,4,4,0,0,0,0

startup_message db 13,10
                db ' Crappy Adventure Game Engine (CAGE)',13,10
                db ' Interpreter version 1.0',13,10
                db ' Copyright (c) 1998 Kent Hansen',13,10,'$'

no_open         db 13,10,' ERROR: Could not open script.',13,10,'$'

videomem        dd 0A0000h

virtual_screen  db 320*200*4 dup (?)
palette         db 768 dup (?)

item_table      db 65536/8 dup (?)
flag_table      db 65536/8 dup (?)
var_table       dw 65536 dup (?)

mouse_x         dw ?
mouse_y         dw ?
button_status   db ?

input_file      db 128 dup (?)
script_buffer   db 65536 dup (?)

CODESEG

start:

xor     eax,eax
mov     ecx,8192/4
mov     edi,offset item_table
rep     stosd
mov     ecx,8192/4
mov     edi,offset flag_table
rep     stosd
mov     ecx,65536/2
mov     edi,offset var_table
rep     stosd

mov     ah,09
mov     edx,offset startup_message
int     21h

mov     ax,0EE02h
int     31h

sub     [videomem],ebx

movzx   ecx,[byte ptr esi + 80h]        ; get length of command tail
jcxz    terminate
add     esi,81h                         ; ESI points to first character
find_first_char:
cmp     [byte ptr esi],20h              ; space?
jnz     copy_filename                   ; if not, copy ASCII string
inc     esi                             ; next char
dec     cl                              ; tried all?
jz      terminate                       ; yes, end program
jmp     find_first_char                 ; no, try again

copy_filename:
mov     edi,offset input_file
rep     movsb
mov     [byte ptr edi],0

mov     ax,3D00h
mov     edx,offset input_file
int     21h                             ; attempt to open file
jnc     read_file                       ; if CF not set, it worked

mov     ah,09
mov     edx,offset no_open
int     21h                             ; display error message
jmp     terminate

read_file:
mov     bx,ax                           ; BX contains filehandle
mov     ah,3Fh
mov     edx,offset script_buffer
mov     ecx,10000h                      ; attempt to read 64K
int     21h

mov     ax,13h
int     10h                             ; set gfx mode - 320x200x256 (MCGA)

mov     ax,1
int     33h                             ; show mouse cursor

main_loop:
call    Run_Script
call    Wait_Vrt
in      al,60h
dec     al
jnz     main_loop

mov     ax,3
int     10h
mov     ax,4c00h
int     21h

;*****************************************************************************
;                              RUN CURRENT SCRIPT
;*****************************************************************************

PROC    Run_Script

mov     ax,3
int     33h                             ; retrieve mouse information
shr     cx,1
mov     [mouse_x],cx
mov     [mouse_y],dx
mov     [button_status],bl

mov     esi,offset script_buffer + 4    ; ESI points to first instruction
exec_instruction:
lodsb                                   ; get command number in AL
cmp     al,0FFh
je      END_OF_SCRIPT
movzx   ebx,al
jmp     [jump_table + ebx*4]            ; jump to instruction handler

GET_ITEM:
lodsw
mov     bx,ax
shr     bx,3
mov     cl,al
and     cl,7
mov     al,00000001b
rol     al,cl
or      [item_table + ebx],al
jmp     exec_instruction

DROP_ITEM:
lodsw
mov     bx,ax
shr     bx,3
mov     cl,al
and     cl,7
mov     al,11111110b
rol     al,cl
and     [item_table + ebx],al
jmp     exec_instruction

PRINT:
lodsw
push    esi
call    find_string
mov     edi,[videomem]
call    DisplayString
mov     ah,00
int     16h
pop     esi
jmp     exec_instruction

LOAD_SCRIPT:
lodsw
push    esi
call    find_string
mov     edx,esi
pop     esi
mov     ax,3D00h
int     21h
mov     bx,ax
mov     ah,3Fh
mov     ecx,10000h
mov     edx,offset script_buffer
int     21h
jmp     END_OF_SCRIPT

PLAY_SND:

SHOW_PIC:

SET_FLAG:
lodsw
mov     bx,ax
shr     bx,3
mov     cl,al
and     cl,7
mov     al,00000001b
rol     al,cl
or      [flag_table + ebx],al
jmp     exec_instruction

RESET_FLAG:
lodsw
mov     bx,ax
shr     bx,3
mov     cl,al
and     cl,7
mov     al,11111110b
rol     al,cl
and     [flag_table + ebx],al
jmp     exec_instruction

TOGGLE_FLAG:
lodsw
mov     bx,ax
shr     bx,3
mov     cl,al
and     cl,7
mov     al,00000001b
rol     al,cl
xor     [flag_table + ebx],al
jmp     exec_instruction

SET_VAR:
lodsw
mov     bx,ax
lodsw
mov     [var_table + ebx*2],ax
jmp     exec_instruction

INC_VAR:
lodsw
mov     bx,ax
inc     [var_table + ebx*2]
jmp     exec_instruction

DEC_VAR:
lodsw
mov     bx,ax
dec     [var_table + ebx*2]
jmp     exec_instruction

ADD_VAR:
lodsw
mov     bx,ax
lodsw
add     [var_table + ebx*2],ax
jmp     exec_instruction

SUB_VAR:
lodsw
mov     bx,ax
lodsw
sub     [var_table + ebx*2],ax
jmp     exec_instruction

MUL_VAR:
lodsw
mov     bx,ax
mov     cx,[var_table + ebx*2]
lodsw
xchg    ax,cx
mul     cx
mov     [var_table + ebx*2],ax
jmp     exec_instruction

DIV_VAR:
lodsw
mov     bx,ax
mov     cx,[var_table + ebx*2]
lodsw
xchg    ax,cx
div     cx
mov     [var_table + ebx*2],ax
jmp     exec_instruction

IF_COORDS:
lodsw
cmp     [mouse_x],ax
jb      false1
lodsw
cmp     [mouse_y],ax
jb      false2
lodsw
cmp     [mouse_x],ax
ja      false3
lodsw
cmp     [mouse_y],ax
ja      false
jmp     exec_instruction
false1:
add     esi,6
jmp     false
false2:
add     esi,4
jmp     false
false3:
add     esi,2
jmp     false

IF_HAS:
lodsw
mov     bx,ax
shr     bx,3
mov     cl,al
and     cl,7
mov     al,00000001b
rol     al,cl
test    [item_table + ebx],al
jnz     exec_instruction
jmp     false

IF_SET:
lodsw
mov     bx,ax
shr     bx,3
mov     cl,al
and     cl,7
mov     al,00000001b
rol     al,cl
test    [flag_table + ebx],al
jnz     exec_instruction
jmp     false

IF_EQUAL:
lodsw
mov     bx,ax
lodsw
cmp     [var_table + ebx*2],ax
je      exec_instruction
jmp     false

IF_GREATER:
lodsw
mov     bx,ax
lodsw
cmp     [var_table + ebx*2],ax
ja      exec_instruction
jmp     false

IF_LESS:
lodsw
mov     bx,ax
lodsw
cmp     [var_table + ebx*2],ax
jb      exec_instruction
jmp     false

ELSE_:
lodsb
cmp     al,17h
je      exec_instruction
mov     bl,al
movzx   eax,[num_args + ebx]
add     esi,eax
jmp     ELSE_

ENDIF_:
jmp     exec_instruction

FADE_OUT:
mov     bx,63
fade_loop:
mov     dx,3c8h
xor     al,al
out     dx,al
inc     dx
mov     edi,offset palette
mov     cx,768
dec_colors:
mov     al,[byte ptr edi]
cmp     al,0
je      out_byte
dec     al
mov     [byte ptr edi],al
out_byte:
out     dx,al
inc     edi
loop    dec_colors
call    wait_vrt
dec     bx
jnz     fade_loop
jmp     exec_instruction

EXIT:
mov     ax,3
int     10h
jmp     terminate

false:
lodsb
cmp     al,16h
je      exec_instruction
mov     bl,al
movzx   eax,[num_args + ebx]
add     esi,eax
jmp     false

END_OF_SCRIPT:
ret

ENDP    Run_Script

terminate:
mov     ax,4c00h
int     21h

PROC    find_string
mov     cx,ax
mov     esi,offset script_buffer
mov     eax,[dword ptr esi]
add     esi,eax
cmp     cx,0
je      @@99
@@10:
lodsb
cmp     al,0
jnz     @@10
dec     cx
jnz     @@10
@@99:
ret
ENDP    find_string

PROC    Wait_Vrt
push    ax dx
    mov     dx,3dah
Vrt:
    in      al,dx
    test    al,1000b        
    jnz     Vrt            
NoVrt:
    in      al,dx
    test    al,1000b         
    jz      NoVrt         
pop     dx ax
    ret
ENDP    Wait_Vrt

end     start
