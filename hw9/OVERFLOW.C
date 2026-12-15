/* Open Watcom C, 16-bit DOS, small memory model. */
#include <dos.h>
#include <stdio.h>

static volatile int overflowed;

static void __interrupt __far on_overflow(void)
{
    overflowed = 1;
}

static void show_add(int a, int b)
{
    int sum;
    void (__interrupt __far *previous)(void);

    overflowed = 0;
    previous = _dos_getvect(4);
    _dos_setvect(4, on_overflow);
    __asm {
        mov ax, a
        add ax, b
        into
        mov sum, ax
    }
    _dos_setvect(4, previous);

    if (overflowed)
        printf("%d + (%d) = Overflow!\n", a, b);
    else
        printf("%d + (%d) = %d\n", a, b, sum);
}

int main(void)
{
    show_add(32766, 1);
    show_add(32767, 1);
    show_add(-32767, -1);
    show_add(-32768, -1);
    show_add(-1, 1);         /* CF = 1, OF = 0 */
    return 0;
}
