# All imports in a writable, non-executable section.
.balign 4096,0
data_start:
import_table:
.long lookup_table-image_start,0,0,kernel_name-image_start,iat_start-image_start
.long 0,0,0,0,0
import_end:
lookup_table:
.quad hint_GetStdHandle-image_start,hint_ReadFile-image_start,hint_WriteFile-image_start,hint_ExitProcess-image_start,hint_GetLastError-image_start,hint_VirtualAlloc-image_start,hint_VirtualFree-image_start,0
iat_start:
imp_GetStdHandle: .quad hint_GetStdHandle-image_start
imp_ReadFile: .quad hint_ReadFile-image_start
imp_WriteFile: .quad hint_WriteFile-image_start
imp_ExitProcess: .quad hint_ExitProcess-image_start
imp_GetLastError: .quad hint_GetLastError-image_start
imp_VirtualAlloc: .quad hint_VirtualAlloc-image_start
imp_VirtualFree: .quad hint_VirtualFree-image_start
.quad 0
iat_end:
kernel_name: .asciz "KERNEL32.dll"
.balign 2
hint_GetStdHandle: .word 0
.asciz "GetStdHandle"
.balign 2
hint_ReadFile: .word 0
.asciz "ReadFile"
.balign 2
hint_WriteFile: .word 0
.asciz "WriteFile"
.balign 2
hint_ExitProcess: .word 0
.asciz "ExitProcess"

.balign 2
hint_GetLastError: .word 0
.asciz "GetLastError"

.balign 2
hint_VirtualAlloc: .word 0
.asciz "VirtualAlloc"
.balign 2
hint_VirtualFree: .word 0
.asciz "VirtualFree"
