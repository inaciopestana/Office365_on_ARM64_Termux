 .text
 .globl entra
entra: movl $1,%eax
 retq
 .globl alvo
alvo:                      # c5550
 .byte 0x40,0x53
 subq $0x20,%rsp
 .byte 0x48,0x8b,0xd9
 movabsq $0x945d9f4218525370,%r10
 movq 0x10(%rcx),%rcx
 movq ponteiro(%rip),%rax
 callq *despacho(%rip)
 movb $1,8(%rbx)
 addq $0x20,%rsp
 popq %rbx
 retq
 .globl chama               # devolve 1 se o objeto foi marcado e o rbx do chamador voltou intacto
chama:
 pushq %rbx
 pushq %rsi
 subq $0x98,%rsp
 movq $0x1234567,%rbx
 movq %rcx,ponteiro(%rip)
 leaq pula(%rip),%rax
 movq %rax,despacho(%rip)
 movq $0,0x50(%rsp)
 movq $0x77,0x58(%rsp)
 leaq 0x48(%rsp),%rcx
 callq alvo
 xorl %eax,%eax
 cmpb $1,0x50(%rsp)
 jne 1f
 cmpq $0x1234567,%rbx
 jne 1f
 movl $1,%eax
1: addq $0x98,%rsp
 popq %rsi
 popq %rbx
 retq
pula: jmpq *%rax
 .globl perde
perde: xorl %ebx,%ebx
 xorl %eax,%eax
 retq
 .globl mantem
mantem: xorl %eax,%eax
 retq
 .data
ponteiro: .quad 0
despacho: .quad 0
 .section .drectve
 .ascii " -export:chama -export:perde -export:mantem"
