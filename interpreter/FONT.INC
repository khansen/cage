fontorder       db '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ'
                db 'abcdefghijklmnopqrstuvwxyz ,.;:_-<>!'
                db '@#$%&*()=?+\/[]{}'

include "courier.fnt"

PROC    DisplayString

; EDI = where to display string
; ESI = actual text string

@@10:
lodsb
cmp     al,0
je      @@99

push    esi
mov     esi,offset fontorder
xor     ebx,ebx
@@20:
cmp     [byte ptr esi],al
je      @@30
add     bx,7
inc     esi
jmp     @@20

@@30:
mov     esi,offset fontdata
add     esi,ebx
mov     bl,11
push    edi
@@40:
mov     ecx,7
rep     movsb
add     edi,320-7
add     esi,625-7
dec     bl
jnz     @@40
pop     edi
add     edi,7

pop     esi
jmp     @@10

@@99:
ret
ENDP    
