; Hex | Command         | Description               | Syntax
;-----+-----------------+---------------------------+--------
; 00  | get.item        | Gets an item              | get.item (item)
; 01  | drop.item       | Drops an item             | drop.item (item)
; 02  | print           | Displays a string of text | print ("string")
; 03  | load.script     | Loads a script file       | load.script ("filename")
; 04  | show.pic        | Displays a picture        | show.pic ("filename")
; 05  | play.snd        | Plays a sound file        | play.snd ("filename")
; 06  | reset.flag      | Resets a flag             | reset.flag (flag)
; 07  | set.flag        | Sets a flag               | set.flag (flag)
; 08  | toggle.flag     | Toggles a flag            | toggle.flag (flag)
; 09  | set.var         | Sets a variable           | set.var (var,value)
; 0A  | inc.var         | Increases a variable      | inc.var (var)
; 0B  | dec.var         | Decreases a variable      | dec.var (var)
; 0C  | add.var         | Add value to variable     | add.var (var,value)
; 0D  | sub.var         | Sub value to variable     | sub.var (var,value)
; 0E  | mul.var         | Multiply var by value     | mul.var (var,value)
; 0F  | div.var         | Divide var by value       | div.var (var,value)
; 10  | if.command      | Check if command used     | if.command (command)
; 11  | if.coords       | Check mouse-coords        | if.coords (x1,y1,x2,y2)
; 12  | if.has          | Check if you have item    | if.has (item)
; 13  | if.set          | Tests a flag              | if.set (flag)
; 14  | if.equal        | Tests a variable          | if.equal (var,value)
; 15  | if.greater      | Tests a variable          | if.greater (var,value)
; 16  | if.less         | Tests a variable          | if.less (var,value)
; 17  | else            |                           | else
; 18  | endif           |                           | endif
; 19  | fade.out        | fades out the screen      | fade.out
; 1A  | exit            | Returns control to DOS    | exit
; 1B  | init.flag       | Initialize a flag         | init.flag (flag)
; 1C  | init.var        | Initialize a variable     | init.var (variable)
; 1D  | init.item       | Initialize an item        | init.item (item)

IDEAL
P386N
MODEL FLAT
STACK 1000h
jumps
dataseg

command_table   db 04,'open'
                db 05,'close'
                db 05,'speak'
                db 04,'give'
                db 04,'take'
                db 04,'look'
                db 03,'use'
                db 04,'pull'
                db 04,'push'

instr_table     db 08,'get.item'
                db 09,'drop.item'
                db 05,'print'
                db 11,'load.script'
                db 08,'show.pic'
                db 08,'play.snd'
                db 10,'reset.flag'
                db 08,'set.flag'
                db 11,'toggle.flag'
                db 07,'set.var'
                db 07,'inc.var'
                db 07,'dec.var'
                db 07,'add.var'
                db 07,'sub.var'
                db 07,'mul.var'
                db 07,'div.var'
                db 09,'if.coords'
                db 06,'if.has'
                db 06,'if.set'
                db 08,'if.equal'
                db 10,'if.greater'
                db 07,'if.less'
                db 04,'else'
                db 05,'endif'
                db 08,'fade.out'
                db 04,'exit'
                db 09,'init.flag'
                db 08,'init.var'
                db 09,'init.item'

jump_table      dd GET_DROP_ITEM
                dd GET_DROP_ITEM
                dd PRINT_LOAD_SHOW_PLAY
                dd PRINT_LOAD_SHOW_PLAY
                dd PRINT_LOAD_SHOW_PLAY
                dd PRINT_LOAD_SHOW_PLAY
                dd SET_RESET_TOGGLE_FLAG
                dd SET_RESET_TOGGLE_FLAG
                dd SET_RESET_TOGGLE_FLAG
                dd SET_INC_DEC_ADD_SUB_MUL_DIV_VAR
                dd SET_INC_DEC_ADD_SUB_MUL_DIV_VAR
                dd SET_INC_DEC_ADD_SUB_MUL_DIV_VAR
                dd SET_INC_DEC_ADD_SUB_MUL_DIV_VAR
                dd SET_INC_DEC_ADD_SUB_MUL_DIV_VAR
                dd SET_INC_DEC_ADD_SUB_MUL_DIV_VAR
                dd SET_INC_DEC_ADD_SUB_MUL_DIV_VAR
                dd IF_COORDS
                dd IF_HAS
                dd IF_SET
                dd IF_EQUAL_GREATER_LESS
                dd IF_EQUAL_GREATER_LESS
                dd IF_EQUAL_GREATER_LESS
                dd ELSE_
                dd ENDIF_
                dd FADE_OUT
                dd EXIT
                dd INIT_FLAG
                dd INIT_VAR
                dd INIT_ITEM

num_args        db 1,1,0,0,0,0,1,1,1,2,1,1,2,2,2,2
                db 4,1,1,2,2,2,0,0,0,0,1,1,1

line_number     dw 0

xtra_error      db 13,10,' ERROR: Extra characters on line$'
init_error      db 13,10,' ERROR: Variable has not been initialized$'
expr_error      db 13,10,' ERROR: Need expression$'
illegal_command db 13,10,' ERROR: Illegal command encountered$'
compile_1       db 13,10,' File compiled: $'
compile_2       db 13,10,' Output file:   $'
no_open         db 13,10,' ERROR: Could not open file.',13,10,'$'

startup_message db 13,10
                db ' Adventure Scripting Language (ASL)',13,10
                db ' Compiler version 1.0',13,10
                db ' Copyright (c) 1998 Kent Hansen',13,10,'$'

flag_count      dw 0                    ; number of flags initialized
var_count       dw 0                    ; number of variables initialized
item_count      dw 0                    ; number of items initialized
string_count    dw 0

flag_ofs        dd 0
var_ofs         dd 0
item_ofs        dd 0

flag_table      db 256*64 dup (?)
var_table       db 256*64 dup (?)
item_table      db 256*64 dup (?)

file_buffer     db 10000h dup (?)
clean_buffer    db 10000h dup (?)
input_file      db 128 dup (?)

codeseg

start:

mov     ah,09
mov     edx,offset startup_message
int     21h

mov     ax,0EE02h
int     31h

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
mov     edx,offset file_buffer
mov     ecx,10000h                      ; attempt to read 64K
int     21h

;*****************************************************************************
;       convert file's content to lower case, remove spaces, CR and LF
;*****************************************************************************

mov     ecx,eax                         ; ECX contains number of bytes read
mov     esi,offset file_buffer
mov     edi,offset clean_buffer
convert_text:
cmp     [word ptr esi],'"('
je      text_copy
lodsb
cmp     al,10                           ; skip if Carriage Return
je      skip_char
cmp     al,32                           ; skip if space
je      skip_char
cmp     al,65                           ; check lower limit ("A")
jb      write_char
cmp     al,90                           ; check upper limit ("Z")
ja      write_char
add     al,32                           ; convert to lower case
write_char:
stosb
skip_char:
loop    convert_text

mov     [byte ptr edi],0FFh             ; FF = END OF SOURCE CODE

mov     esi,offset clean_buffer         ; clean ASCII source code
mov     edi,offset file_buffer + 4      ; where binary output will be stored
compile_data:

cmp     [byte ptr esi],0FFh             ; reached end of source code?
je      write_to_disk                   ; if so, write output to disk

cmp     [byte ptr esi],13
jnz     prepare_find
inc     esi
jmp     compile_data

text_copy:
cmp     [word ptr esi],')"'
je      convert_text
movsb
loop    text_copy

prepare_find:
inc     [line_number]
xor     eax,eax                         ; start at command #0
push    edi
mov     edi,offset instr_table          ; table of ASCII instructions
find_command:
push    esi
movzx   ecx,[byte ptr edi]              ; get length of ASCII instruction
inc     edi                             ; EDI points to actual text
repe    cmpsb                           ; compare while ESI=EDI
pop     esi
jcxz    go_command                      ; if CX = zero, all chars matched
add     edi,ecx                         ; EDI points to next instruction
inc     eax                             ; next command #
cmp     eax,1Dh                         ; tried all instructions?
jnz     find_command                    ; nope, try another

mov     ah,09
mov     edx,offset illegal_command
int     21h
jmp     disp_line_number

go_command:
pop     edi
jmp     [jump_table + eax*4]

PRINT_LOAD_SHOW_PLAY:
stosb
mov     ax,[string_count]
stosw
inc     [string_count]
hehe:
cmp     [word ptr esi],'"('
je      hehe2
cmp     [byte ptr esi],13
je      need_expression
inc     esi
jmp     hehe
hehe2:
cmp     [word ptr esi],')"'
je      hehe3
cmp     [byte ptr esi],13
je      need_expression
inc     esi
jmp     hehe2
hehe3:
add     esi,2
cmp     [byte ptr esi],13
jnz     too_many_chars
jmp     compile_data

GET_DROP_ITEM:
mov     ebp,offset item_table
movzx   edx,[item_count]
jmp     COPY_PARAMS

SET_RESET_TOGGLE_FLAG:
mov     ebp,offset flag_table
movzx   edx,[flag_count]
jmp     COPY_PARAMS

SET_INC_DEC_ADD_SUB_MUL_DIV_VAR:
mov     ebp,offset var_table
movzx   edx,[var_count]
jmp     COPY_PARAMS

IF_COORDS:
jmp     COPY_PARAMS

IF_HAS:
mov     ebp,offset item_table
movzx   edx,[item_count]
jmp     COPY_PARAMS

IF_SET:
mov     ebp,offset flag_table
movzx   edx,[flag_count]
jmp     COPY_PARAMS

IF_EQUAL_GREATER_LESS:
mov     ebp,offset var_table
movzx   edx,[var_count]
jmp     COPY_PARAMS

INIT_FLAG:
push    edi
mov     edi,offset flag_table
mov     eax,[flag_ofs]
add     edi,eax
call    copy_string
mov     [flag_ofs],eax
pop     edi
add     esi,2
inc     [flag_count]
jmp     compile_data

INIT_VAR:
push    edi
mov     edi,offset var_table
mov     eax,[var_ofs]
add     edi,eax
call    copy_string
mov     [var_ofs],eax
pop     edi
add     esi,2
inc     [var_count]
jmp     compile_data

INIT_ITEM:
push    edi
mov     edi,offset item_table
mov     eax,[item_ofs]
add     edi,eax
call    copy_string
mov     [item_ofs],eax
pop     edi
add     esi,2
inc     [item_count]
jmp     compile_data

ELSE_:
cmp     [byte ptr esi+4],13
jnz     too_many_chars
stosb
add     esi,5
jmp     compile_data
ENDIF_:
cmp     [byte ptr esi+5],13
jnz     too_many_chars
stosb
add     esi,6
jmp     compile_data
FADE_OUT:
cmp     [byte ptr esi+8],13
jnz     too_many_chars
stosb
add     esi,9
jmp     compile_data
EXIT:
cmp     [byte ptr esi+4],13
jnz     too_many_chars
stosb
add     esi,5
jmp     compile_data

;*****************************************************************************
;                             COPY X PARAMETERS
;*****************************************************************************

COPY_PARAMS:
stosb                                   ; first, write command number
movzx   ecx,[num_args + eax]            ; fetch number of arguments
param_loop:
call    find_string                     ; get one parameter
stosw                                   ; write it
dec     ecx
jnz     param_loop

end_of_line:
cmp     [byte ptr esi],13
je      compile_data
inc     esi
jmp     end_of_line

too_many_chars:
mov     ah,09
mov     edx,offset xtra_error
int     21h

disp_line_number:
mov     ah,02
mov     dl,' '
int     21h
mov     dl,'('
int     21h
mov     ax,[line_number]
call    NumToASCII
mov     ah,02
mov     dl,')'
int     21h
mov     dl,13
int     21h
sub     dl,3
int     21h
jmp     terminate

need_expression:
mov     ah,09
mov     edx,offset expr_error           ; display error message
int     21h
jmp     disp_line_number

no_init:
mov     ah,09
mov     edx,offset init_error           ; display error message
int     21h
jmp     disp_line_number

write_to_disk:

mov     al,0FFh
stosb

mov     ah,09
mov     edx,offset compile_1
int     21h

mov     esi,offset input_file
call    disp_string

mov     esi,offset input_file
find_dot:
cmp     [byte ptr esi],'.'
je      found_dot
inc     esi
jmp     find_dot
found_dot:
mov     [byte ptr esi+1],'B'
mov     [byte ptr esi+2],'I'
mov     [byte ptr esi+3],'N'
mov     [byte ptr esi+4],0

mov     ah,09
mov     edx,offset compile_2
int     21h

mov     esi,offset input_file
call    disp_string
mov     dl,13
int     21h
sub     dl,3
int     21h

mov     ah,3Ch
xor     cx,cx
mov     edx,offset input_file
int     21h
mov     bx,ax
mov     ah,40h
mov     edx,offset file_buffer
mov     ecx,edi
sub     ecx,edx
mov     [dword ptr edx],ecx
int     21h

mov     esi,offset clean_buffer
mov     edi,offset file_buffer
find_text:
cmp     [byte ptr esi],0FFh
je      write_text
cmp     [word ptr esi-2],'"('
je      copy_text
inc     esi
jmp     find_text
copy_text:
movsb
cmp     [word ptr esi],')"'
je      end_of_string
jmp     copy_text
end_of_string:
xor     al,al
stosb
jmp     find_text

write_text:
mov     ah,40h
mov     edx,offset file_buffer
mov     ecx,edi
sub     ecx,edx
int     21h

terminate:
mov     ax,4c00h
int     21h

PROC    copy_string

@@10:
cmp     [byte ptr esi],'('              ; reached start of string?
je      @@20
cmp     [byte ptr esi],13               ; end of line and still no string?
je      need_expression                 ; if so, display error message
inc     esi
jmp     @@10
@@20:
inc     esi                             ; ESI points to text string

xor     ebx,ebx                         ; clear char count
push    edi
inc     edi
@@30:
cmp     [byte ptr esi],')'              ; reached end of string?
je      @@99                            ; yup, end string copy
cmp     [byte ptr esi],13               ; end of line and still no string?
je      need_expression                 ; if so, display error message
movsb
inc     bl                              ; increase char count
jmp     @@30                            ; do another char
@@99:
cmp     [byte ptr esi+1],13
jnz     too_many_chars
pop     edi                             ; restore EDI
mov     [byte ptr edi],bl               ; write length of string
add     eax,ebx                         ; add to table offset
inc     eax
ret
ENDP    copy_string

PROC    find_string
push    ecx edx edi
@@10:
cmp     [byte ptr esi],'('
je      @@20
cmp     [byte ptr esi],','
je      @@20
cmp     [byte ptr esi],13
je      need_expression
inc     esi
jmp     @@10
@@20:
inc     esi
cmp     [byte ptr esi],'0'
jb      @@OK
cmp     [byte ptr esi],'9'
ja      @@OK
call    AscToNum
jmp     @@30

@@OK:
cmp     edx,0
je      no_init
xor     eax,eax
mov     edi,ebp
@@40:
push    esi
movzx   ecx,[byte ptr edi]
inc     edi
repe    cmpsb
pop     esi
jcxz    @@30
inc     eax
dec     edx
jz      no_init
add     edi,ecx
jmp     @@40
@@30:
cmp     [byte ptr esi],')'
je      @@99
cmp     [byte ptr esi],','
je      @@99
cmp     [byte ptr esi],13
je      need_expression
inc     esi
jmp     @@30
@@99:
pop     edi edx ecx
ret
ENDP    find_string

PROC    disp_string
mov     ah,02
@@10:
mov     dl,[byte ptr esi]
cmp     dl,0
je      @@99
int     21h
inc     esi
jmp     @@10
@@99:
ret
ENDP    disp_string

;*****************************************************************************
;                   CONVERT A 4-BIT VALUE (0-F) TO ASCII
;*****************************************************************************

PROC    HexDigit
cmp     dl,10
jb      @@10
add     dl,'A'-10
ret
@@10:
or      dl,"0"                          ;add 30h
ret
ENDP    HexDigit

;*****************************************************************************
;             CONVERT A NUMBER (BASE 2,10,16) TO AN ASCII STRING
;*****************************************************************************

PROC    NumToASCII
mov     bx,10
mov     cx,3
@@10:
xor     dx,dx
div     bx
push    dx
loop    @@10
mov     cx,3
mov     ah,02
@@20:
pop     dx
call    HexDigit
int     21h
loop    @@20
ret
ENDP    NumToASCII

;*****************************************************************************
;                  CONVERT AN ASCII DIGIT TO A 4-BIT VALUE
;*****************************************************************************

PROC    ValCh
cmp     dl,'9'
jbe     @@10
sub     dl,7
cmp     dl,'a'-7
jb      @@10
sub     dl,20h
@@10:
sub     dl,30h
ret
ENDP    ValCh

;*****************************************************************************
;                     CONVERT AN ASCII STRING TO A NUMBER
;*****************************************************************************

PROC    AscToNum
@@01:
cmp     [byte ptr esi],')'
je      @@02
cmp     [byte ptr esi],','
je      @@02
inc     esi
jmp     @@01
@@02:
xor     ax,ax
mov     bx,10
mov     cx,1                            ; multiplier
@@10:
dec     esi
cmp     [byte ptr esi],'('              ; at front of string?
je      @@99                            ; if so, exit
cmp     [byte ptr esi],','
je      @@99
movzx   dx,[byte ptr esi]               ; DL = ASCII number
call    ValCh                           ; convert to 4-bit value
push    cx
xchg    ax,cx
mul     dx
add     cx,ax
pop     ax
mul     bx
xchg    ax,cx
jmp     @@10
@@99:
inc     esi
ret
ENDP    AscToNum

end     start
