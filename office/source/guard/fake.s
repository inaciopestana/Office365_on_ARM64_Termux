 .text
 .globl entry
entry: movl $1,%eax
 retq
 .globl target
target:                      # c5550
 .byte 0x40,0x53
 subq $0x20,%rsp
 .byte 0x48,0x8b,0xd9
 movabsq $0x945d9f4218525370,%r10
 movq 0x10(%rcx),%rcx
 movq pointer(%rip),%rax
 callq *dispatch(%rip)
 movb $1,8(%rbx)
 addq $0x20,%rsp
 popq %rbx
 retq
 .globl call_it               # returns 1 if the object was marked and the caller's rbx came back intact
call_it:
 pushq %rbx
 pushq %rsi
 subq $0x98,%rsp
 movq $0x1234567,%rbx
 movq %rcx,pointer(%rip)
 leaq jump_out(%rip),%rax
 movq %rax,dispatch(%rip)
 movq $0,0x50(%rsp)
 movq $0x77,0x58(%rsp)
 leaq 0x48(%rsp),%rcx
 callq target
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
jump_out: jmpq *%rax
 .globl loses
loses: xorl %ebx,%ebx
 xorl %eax,%eax
 retq
 .globl keeps
keeps: xorl %eax,%eax
 retq
 .data
pointer: .quad 0
dispatch: .quad 0
 .section .drectve
 .ascii " -export:call_it -export:loses -export:keeps"
