// The few functions the compiler may call by itself, for modules made by Native.ahk. No CRT, no compiler-rt.
// Compiled with -ffreestanding -fno-builtin; everything is weak, so a module may bring its own version.
typedef long long I; typedef unsigned long long U; typedef unsigned U4; typedef unsigned char B; typedef __SIZE_TYPE__ S;
#define API extern "C" __attribute__((weak))
typedef char V16 __attribute__((vector_size(16), aligned(1), may_alias));
typedef U U8 __attribute__((aligned(1), may_alias));
typedef U4 U4u __attribute__((aligned(1), may_alias));
typedef unsigned short U2 __attribute__((aligned(1), may_alias));

API int _fltused = 0;

// Also correct for overlapping buffers: small sizes read everything before the first write.
static __attribute__((always_inline)) void *move(void *dst, const void *src, S n)
{
	B *d = (B *)dst; const B *s = (const B *)src;
	if (n <= 16) {
		if (n >= 8) { U a = *(U8 *)s, b = *(U8 *)(s + n - 8); *(U8 *)d = a; *(U8 *)(d + n - 8) = b; }
		else if (n >= 4) { U4 a = *(U4u *)s, b = *(U4u *)(s + n - 4); *(U4u *)d = a; *(U4u *)(d + n - 4) = b; }
		else if (n) { B a = s[0], b = s[n >> 1], c = s[n - 1]; d[0] = a; d[n >> 1] = b; d[n - 1] = c; }
		return dst;
	}
	V16 head = *(V16 *)s, tail = *(V16 *)(s + n - 16);
	if ((S)(d - s) >= n) {
		if (n >= 2048) {
			S c = n;
			__asm__ volatile("rep movsb" : "+D"(d), "+S"(s), "+c"(c) : : "memory");
			return dst;
		}
		for (S i = 16; i < n - 16; i += 16) { V16 x = *(V16 *)(s + i); *(V16 *)(d + i) = x; }
	}
	else
		for (S i = n - 16; i > 16; ) { i -= 16; V16 x = *(V16 *)(s + i); *(V16 *)(d + i) = x; }
	*(V16 *)d = head; *(V16 *)(d + n - 16) = tail;
	return dst;
}
API void *memcpy(void *d, const void *s, S n) { return move(d, s, n); }
API void *memmove(void *d, const void *s, S n) { return move(d, s, n); }

API void *memset(void *dst, int c, S n)
{
	B *d = (B *)dst; U v = (B)c * 0x0101010101010101ULL;
	if (n < 16) {
		if (n >= 8) { *(U8 *)d = v; *(U8 *)(d + n - 8) = v; }
		else if (n >= 4) { *(U4u *)d = (U4)v; *(U4u *)(d + n - 4) = (U4)v; }
		else if (n) { d[0] = (B)c; d[n >> 1] = (B)c; d[n - 1] = (B)c; }
		return dst;
	}
	typedef U V2 __attribute__((vector_size(16)));
	V16 x = (V16)(V2){ v, v };
	for (S i = 0; i < n - 16; i += 16) *(V16 *)(d + i) = x;
	*(V16 *)(d + n - 16) = x;
	return dst;
}
API int memcmp(const void *a, const void *b, S n)
{
	const B *p = (const B *)a, *q = (const B *)b;
	for (; n >= 8 && *(U8 *)p == *(U8 *)q; n -= 8) p += 8, q += 8;
	for (; n; --n, ++p, ++q) if (*p != *q) return *p - *q;
	return 0;
}
API S strlen(const char *s) { const char *p = s; while (*p) ++p; return p - s; }
API S wcslen(const wchar_t *s) { const wchar_t *p = s; while (*p) ++p; return p - s; }

// Rounding needs SSE4.1 to be inline. Results are exact, so they equal the CRT's.
static inline U bits(double x) { return __builtin_bit_cast(U, x); }
static inline double real(U x) { return __builtin_bit_cast(double, x); }
#define SIGN 0x8000000000000000ULL
API double trunc(double x)
{
	int e = (int)(bits(x) >> 52 & 0x7ff) - 1023;
	if (e >= 52) return e == 1024 && bits(x) << 12 ? x + x : x;
	return real(bits(x) & (e < 0 ? SIGN : ~(0x000fffffffffffffULL >> e)));
}
API double floor(double x) { double t = trunc(x); return t > x ? t - 1.0 : t; }
API double ceil(double x)
{
	double t = trunc(x);
	return t < x ? real(bits(t + 1.0) | (bits(x) & SIGN)) : t;
}
API double fmod(double x, double y)
{
	U ux = bits(x), uy = bits(y) & ~SIGN, sx = ux & SIGN;
	ux &= ~SIGN;
	if (!uy || ux >= 0x7ff0000000000000ULL || uy > 0x7ff0000000000000ULL) return (x * y) / (x * y);
	if (ux < uy) return x;
	int ex = (int)(ux >> 52), ey = (int)(uy >> 52);
	U mx = ux & 0xfffffffffffffULL, my = uy & 0xfffffffffffffULL;
	if (ex) mx |= 1ULL << 52; else for (ex = 1; !(mx >> 52); --ex) mx <<= 1;
	if (ey) my |= 1ULL << 52; else for (ey = 1; !(my >> 52); --ey) my <<= 1;
	for (; ex > ey; --ex) { if (mx >= my) mx -= my; mx <<= 1; }
	if (mx >= my) mx -= my;
	if (!mx) return real(sx);
	for (; !(mx >> 52); --ey) mx <<= 1;
	return real(sx | (ey > 0 ? (U)ey << 52 | (mx & 0xfffffffffffffULL) : mx >> (1 - ey)));
}

#ifdef __x86_64__
// Probes the stack for frames above 4 KB; rax = size, all registers are kept.
__asm__(
	".text\n.globl ___chkstk_ms\n.weak ___chkstk_ms\n.def ___chkstk_ms; .scl 2; .type 32; .endef\n.seh_proc ___chkstk_ms\n"
	"___chkstk_ms:\n\tpushq %rcx\n\t.seh_pushreg %rcx\n\tpushq %rax\n\t.seh_pushreg %rax\n\t.seh_endprologue\n"
	"\tcmpq $0x1000,%rax\n\tleaq 24(%rsp),%rcx\n\tjb 1f\n"
	"2:\tsubq $0x1000,%rcx\n\torb $0,(%rcx)\n\tsubq $0x1000,%rax\n\tcmpq $0x1000,%rax\n\tja 2b\n"
	"1:\tsubq %rax,%rcx\n\torb $0,(%rcx)\n\tpopq %rax\n\tpopq %rcx\n\tretq\n.seh_endproc\n");
#else
// The same for x86, but it also lowers esp by eax.
__asm__(
	".text\n.globl __alloca\n.globl ___chkstk\n__alloca:\n___chkstk:\n"
	"\tpushl %ecx\n\tleal 8(%esp),%ecx\n\tcmpl $0x1000,%eax\n\tjb 1f\n"
	"2:\tsubl $0x1000,%ecx\n\torb $0,(%ecx)\n\tsubl $0x1000,%eax\n\tcmpl $0x1000,%eax\n\tja 2b\n"
	"1:\tsubl %eax,%ecx\n\torb $0,(%ecx)\n\tleal 4(%esp),%eax\n\tmovl %ecx,%esp\n\tmovl -4(%eax),%ecx\n"
	"\tpushl (%eax)\n\tsubl %esp,%eax\n\tret\n");

// 64-bit division (Hacker's Delight, divlu/udivdi3). Division by zero raises the usual exception.
static __attribute__((always_inline)) U4 divl(U4 hi, U4 lo, U4 d, U4 &rem)
{
	U4 q;
	__asm__("divl %4" : "=a"(q), "=d"(rem) : "0"(lo), "1"(hi), "r"(d) : "cc");
	return q;
}
static __attribute__((always_inline)) U udivmod(U n, U d, U &rem)
{
	U4 r, dh = (U4)(d >> 32), nh = (U4)(n >> 32);
	if (!dh) {
		U4 q1 = 0;
		if (nh >= (U4)d) { q1 = divl(0, nh, (U4)d, r); nh = r; }
		U4 q0 = divl(nh, (U4)n, (U4)d, r);
		rem = r;
		return (U)q1 << 32 | q0;
	}
	if (n < d) { rem = n; return 0; }
	int s = __builtin_clz(dh);
	U n1 = n >> 1;
	U4 q = divl((U4)(n1 >> 32), (U4)n1, (U4)((d << s) >> 32), r);
	q = (U4)(((U)q << s) >> 31);
	if (q) --q;
	U m = n - (U)q * d;
	if (m >= d) ++q, m -= d;
	rem = m;
	return q;
}
API U __udivdi3(U n, U d) { U r; return udivmod(n, d, r); }
API U __umoddi3(U n, U d) { U r; udivmod(n, d, r); return r; }
API U __udivmoddi4(U n, U d, U *rem) { U r, q = udivmod(n, d, r); if (rem) *rem = r; return q; }
API I __divdi3(I n, I d)
{
	U sn = n >> 63, sd = d >> 63, r, q = udivmod(((U)n ^ sn) - sn, ((U)d ^ sd) - sd, r);
	return (I)((q ^ sn ^ sd) - (sn ^ sd));
}
API I __moddi3(I n, I d)
{
	U sn = n >> 63, sd = d >> 63, r;
	udivmod(((U)n ^ sn) - sn, ((U)d ^ sd) - sd, r);
	return (I)((r ^ sn) - sn);
}
API U __fixunsdfdi(double x) { return x >= 9223372036854775808.0 ? (U)(I)(x - 9223372036854775808.0) ^ SIGN : (U)(I)x; }
#endif
