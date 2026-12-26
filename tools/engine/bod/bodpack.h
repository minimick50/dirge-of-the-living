// Lossless packing that knows what it is looking at: meshes, by predicting every number from the shape around it and storing only the difference.
// The same functions pack (E) and unpack (not E), so that the two cannot drift apart. Every guess uses only + - * / and square roots on
// doubles, which come out the same on every PC, so what is unpacked is the original, bit for bit.
#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <memory>
#include <vector>
#ifdef __SSE4_1__
#include <smmintrin.h>
#endif
namespace bod {
typedef uint8_t u8; typedef uint16_t u16; typedef uint32_t u32; typedef uint64_t u64; typedef int64_t i64; typedef int32_t i32; typedef int8_t i8; typedef int16_t i16;

// ---------------------------------------------------------------- numbers, in as few bits as they deserve
#ifdef BODSTAT
extern double bodcost[64]; extern int bodtag, bodcnt[8];
#define TAG(n) bodtag = n
#define COST(x) if (E) bodcost[bodtag] += (x)
#elif defined(BODTIME)
extern double bodcost[64]; extern int bodtag; extern u64 bodlast;
#define TAG(n) do { u64 t_ = __builtin_ia32_rdtsc(); bodcost[bodtag] += double(t_ - bodlast); bodlast = t_; bodtag = n; } while (0)
#define COST(x)
#else
#define TAG(n)
#define COST(x)
#endif
// how likely each answer is, learnt while going along: once quickly and once slowly, and the two are averaged
struct Bit { u16 a = 32768, b = 32768; u8 n = 0; };
template <int K> struct Sym { u16 a[K], b[K]; u8 n = 0; Sym() { for (int i = 0; i < K; i++) a[i] = b[i] = u16(32768 * i / K); } }; // the sum of everything before each
struct Aims { alignas(16) u16 t16[16][16], t8[8][8]; constexpr Aims() : t16(), t8() { for (int v = 0; v < 16; v++) for (int i = 0; i < 16; i++) t16[v][i] = u16(i > v ? 32768 - 16 + i : i); for (int v = 0; v < 8; v++) for (int i = 0; i < 8; i++) t8[v][i] = u16(i > v ? 32768 - 8 + i : i); } };
static constexpr Aims AIM; // where each sum moves to when an answer has been given
static const u8 SLOW[32] = {2, 2, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 5, 5, 5, 5, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 7};
#ifdef BODTRAIN
extern char *bodbase; extern size_t bodsize; void bodlearn(const void *m, int k, int v);
#define LEARN(m, k, v) bodlearn(&m, k, v)
#else
#define LEARN(m, k, v)
#endif
template <bool E> struct Coder {
	std::vector<u8> out, bits; const u8 *in = nullptr, *end = nullptr, *rin = nullptr, *rend = nullptr; u64 low = 0, pend = 0, rb = 0; int rn = 0; u32 range = 0xffffffffu, code = 0; u8 cache = 0; bool first = true;
	bool start(const u8 *p, const u8 *e) { if (e - p < 4) return false; u32 n; memcpy(&n, p, 4); p += 4; if (n > size_t(e - p)) return false; in = p; end = p + n; rin = end; rend = e; for (int i = 0; i < 4; i++) code = (code << 8) | next(); return true; }
	inline u32 next() { return in < end ? *in++ : 0; }
	void shift() {
		if (u32(low) < 0xff000000u || (low >> 32)) { if (!first) out.push_back(u8(cache + (low >> 32))); first = false; for (; pend; pend--) out.push_back(u8(0xff + (low >> 32))); cache = u8(low >> 24); } else pend++;
		low = u64(u32(low)) << 8 & 0xffffffffu;
	}
	void finish() { for (int i = 0; i < 5; i++) shift(); while (!out.empty() && !out.back()) out.pop_back(); while (rn > 0) { bits.push_back(u8(rb)); rb >>= 8; rn -= 8; } while (!bits.empty() && !bits.back()) bits.pop_back(); }
	void write(std::vector<u8> &o) { u32 n = u32(out.size()); for (int i = 0; i < 4; i++) o.push_back(u8(n >> (i * 8))); o.insert(o.end(), out.begin(), out.end()); o.insert(o.end(), bits.begin(), bits.end()); }
	inline void norm() { while (range < (1u << 24)) { range <<= 8; if (E) shift(); else code = (code << 8) | next(); } }
	inline int bit(Bit &m, int v) {
		LEARN(m, 2, v);
		u32 p = (u32(m.a) + m.b) >> 1; p = p < 64 ? 64 : (p > 65472 ? 65472 : p); u32 r = (range >> 16) * p; COST(-std::log2((v ? 65536 - p : p) / 65536.0) / 8);
		if (E) { if (v) { low += r; range -= r; } else range = r; } else { v = code >= r; if (v) { code -= r; range -= r; } else range = r; }
		int q = SLOW[m.n]; m.n += m.n < 31; if (v) { m.a -= m.a >> 4; m.b -= m.b >> q; } else { m.a += (65535 - m.a) >> 4; m.b += (65535 - m.b) >> q; }
		norm(); return v;
	}
	template <int K> inline int pick(Sym<K> &m, int v) { // one of K
		LEARN(m, K, v);
		u32 r = range >> 16; int q = SLOW[m.n]; m.n += m.n < 31;
#ifdef __SSE4_1__
		if (K >= 8) { alignas(16) u16 c[K + 8]; __m128i *A = (__m128i *)m.a, *B = (__m128i *)m.b; const __m128i *T = (const __m128i *)(K == 16 ? AIM.t16[0] : AIM.t8[0]); __m128i s0 = _mm_add_epi16(_mm_loadu_si128(A), _mm_loadu_si128(B)), s1 = s0; if (K == 16) s1 = _mm_add_epi16(_mm_loadu_si128(A + 1), _mm_loadu_si128(B + 1)); _mm_store_si128((__m128i *)c, s0); if (K == 16) _mm_store_si128((__m128i *)(c + 8), s1); c[K] = 0;
			if (!E) { u32 x = code / r; __m128i X = _mm_set1_epi16(short(x > 65535 ? 65535 : x)), e0 = _mm_cmpeq_epi16(_mm_min_epu16(s0, X), s0); if (K == 16) { __m128i e1 = _mm_cmpeq_epi16(_mm_min_epu16(s1, X), s1); v = __builtin_popcount(u32(_mm_movemask_epi8(_mm_packs_epi16(e0, e1)))) - 1; } else v = __builtin_popcount(u32(_mm_movemask_epi8(e0))) / 2 - 1; }
			u32 lo = c[v], hi = v + 1 < K ? c[v + 1] : 65536; COST(-std::log2((hi - lo) / 65536.0) / 8); if (E) low += u64(r) * lo; else code -= r * lo; range = r * (hi - lo); __m128i Q = _mm_cvtsi32_si128(q); T += v * (K / 8);
			for (int k = 0; k < K / 8; k++) { __m128i t = _mm_load_si128(T + k), a = _mm_loadu_si128(A + k), b = _mm_loadu_si128(B + k); _mm_storeu_si128(A + k, _mm_add_epi16(a, _mm_srai_epi16(_mm_sub_epi16(t, a), 4))); _mm_storeu_si128(B + k, _mm_add_epi16(b, _mm_sra_epi16(_mm_sub_epi16(t, b), Q))); } norm(); return v; }
#endif
		u32 c[K]; for (int i = 0; i < K; i++) c[i] = u32(m.a[i]) + m.b[i];
		if (!E) { u32 x = code / r; v = -1; for (int i = 0; i < K; i++) v += c[i] <= x; }
		u32 lo = c[v], hi = v + 1 < K ? c[v + 1] : 65536; COST(-std::log2((hi - lo) / 65536.0) / 8); if (E) low += u64(r) * lo; else code -= r * lo; range = r * (hi - lo);
		for (int i = 1; i < K; i++) { i32 t = i > v ? 32768 - K + i : i; m.a[i] = u16(m.a[i] + ((t - m.a[i]) >> 4)); m.b[i] = u16(m.b[i] + ((t - m.b[i]) >> q)); }
		norm(); return v;
	}
	inline u32 raw(u32 v, int n) { // bits that nothing can be said about go into a plain stream of their own
		COST(n / 8.0); if (E) { rb |= u64(n < 32 ? v & ((1u << n) - 1) : v) << rn; rn += n; while (rn >= 8) { bits.push_back(u8(rb)); rb >>= 8; rn -= 8; } return v; }
		while (rn < n) { rb |= u64(rin < rend ? *rin++ : 0) << rn; rn += 8; } u32 o = u32(rb & ((1ull << n) - 1)); rb >>= n; rn -= n; return o;
	}
};
static inline int len_(u32 v) { return v ? 32 - __builtin_clz(v) : 0; }
static inline double ab(double x) { return x < 0 ? -x : x; }
struct Tail { Sym<8> t[10]; Sym<4> u; Bit o, s[8]; }; // the top of a number, once its size is known, and its sign
template <bool E> static inline u32 rest_(Coder<E> &c, Tail &q, int n, u32 v) { if (n < 2) return u32(n); if (n == 2) return 2 | c.bit(q.o, v & 1); if (n == 3) return 4 | c.pick(q.u, v & 3); int left = n - 4; u32 o = 8 | c.pick(q.t[n < 13 ? n - 4 : 9], (v >> left) & 7); return left ? (o << left) | c.raw(v, left) : o; }
struct Num { Sym<16> k; Tail q; }; // mostly little
template <bool E> static inline int size_(Coder<E> &c, Num &q, int n) { int k = c.pick(q.k, n < 15 ? n : 15); if (k == 15) { k = 15 + int(c.raw(u32(n - 15), 5)); if (k > 32) k = 32; } return k; }
template <bool E> static inline u32 num(Coder<E> &c, Num &q, u32 v) { return rest_(c, q.q, size_(c, q, E ? len_(v) : 0), v); }
template <bool E> static inline i32 snum(Coder<E> &c, Num &q, i32 v) { u32 a = E ? (v < 0 ? u32(-i64(v)) : u32(v)) : 0; int n = size_(c, q, len_(a)); if (!n) return 0; a = rest_(c, q.q, n, a); return c.bit(q.q.s[n < 7 ? n : 7], v < 0) ? i32(-i64(a)) : i32(a); }
struct Wide { Sym<16> k; Bit l[16]; Tail q; }; // mostly large, but never above 30 bits
template <bool E> static inline i32 swide(Coder<E> &c, Wide &q, i32 v) { u32 a = E ? (v < 0 ? u32(-i64(v)) : u32(v)) : 0; int n = len_(a), k = c.pick(q.k, n >> 1); n = k << 1 | c.bit(q.l[k], n & 1); if (!n) return 0; a = rest_(c, q.q, n, a); return c.bit(q.q.s[n < 7 ? n : 7], v < 0) ? i32(-i64(a)) : i32(a); }
static inline int mean_(int e, i32 d) { return (e + len_(d < 0 ? u32(-i64(d)) : u32(d)) + 1) / 2; }

// ---------------------------------------------------------------- floats
static inline float f_of(u32 b) { float f; memcpy(&f, &b, 4); return f; }
static inline u32 b_of(float f) { u32 b; memcpy(&b, &f, 4); return b; }
static inline i64 fkey(u32 b) { return (b >> 31) ? -i64(b & 0x7fffffffu) : i64(b); }
static inline u32 fbits(i64 k) { return k < 0 ? (u32(-k) | 0x80000000u) : u32(k); }
struct FloatM { Sym<16> hi[4], lo[4][16]; Bit sg[4]; Wide ma[30]; };
struct FloatS { int e = 100; }; // how far off it has been lately, as a power of two
template <bool E> static u32 fcode(Coder<E> &c, FloatM &m, FloatS &s, u32 x, double pd) {
	u32 pb = b_of(float(pd)); int pe = (pb >> 23) & 255, w = s.e - pe + 23; w = w < 0 ? 0 : (w > 29 ? 29 : w); int q = w < 14 ? 0 : (w < 19 ? 1 : (w < 23 ? 2 : 3)); u32 ps = pb >> 31;
	int de = E ? (int((x >> 23) & 255) - pe + 128) & 255 : 0, dh = c.pick(m.hi[q], de >> 4); de = dh << 4 | c.pick(m.lo[q][dh], de & 15); int xe = (pe + de - 128) & 255; u32 sg = c.bit(m.sg[q], E ? (x >> 31) != ps : 0) ? !ps : ps;
	i32 pm = xe == pe && sg == ps ? i32(pb & 0x7fffff) : (xe > pe || sg != ps ? 0 : 0x7fffff); u32 o = (sg << 31) | (u32(xe) << 23) | (u32(pm + swide(c, m.ma[w], E ? i32(x & 0x7fffff) - pm : 0)) & 0x7fffff);
	int ee = (b_of(float(double(f_of(o)) - pd)) >> 23) & 255; if (ee < 60 || ee == 255) ee = 60; s.e = (s.e * 3 + ee + 2) >> 2; return o;
}

// ---------------------------------------------------------------- directions
struct V3 { double x, y, z; };
static inline V3 operator+(V3 a, V3 b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
static inline V3 operator-(V3 a, V3 b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
static inline V3 operator*(V3 a, double k) { return {a.x * k, a.y * k, a.z * k}; }
static inline V3 cross(V3 a, V3 b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
static inline double dot(V3 a, V3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline V3 unit(V3 a) { double l = dot(a, a); if (!(l > 0)) return {0, 0, 1}; l = std::sqrt(l); return {a.x / l, a.y / l, a.z / l}; }
static inline void oct(V3 n, double &x, double &y) { double s = ab(n.x) + ab(n.y) + ab(n.z); if (!(s > 0)) { x = y = .5; return; } n = {n.x / s, n.y / s, n.z / s}; if (n.z >= 0) { x = n.x; y = n.y; } else { x = (1 - ab(n.y)) * (n.x >= 0 ? 1.0 : -1.0); y = (1 - ab(n.x)) * (n.y >= 0 ? 1.0 : -1.0); } x = x * .5 + .5; y = y * .5 + .5; }
static inline V3 unoct(double x, double y) { x = x * 2 - 1; y = y * 2 - 1; V3 n = {x, y, 1 - ab(x) - ab(y)}; double t = n.z < 0 ? -n.z : 0; if (t > 1) t = 1; n.x += n.x >= 0 ? -t : t; n.y += n.y >= 0 ? -t : t; return unit(n); }
static inline i32 q16(double x) { x *= 65535; return !(x > 0) ? 0 : (x > 65535 ? 65535 : i32(x)); }
static inline double acos_a(double x) { double a = ab(x); if (a > 1) a = 1; double r = 1.570337 + a * (-0.2053972 + a * 0.05147786); r *= std::sqrt(1 - a); return x < 0 ? 3.1415926 - r : r; } // the importer's own rough one
static inline double acos_b(double x) { if (x > 1) x = 1; if (x < -1) x = -1; double t = std::sqrt((1 - x) / 2), k = 2; for (int i = 0; i < 3; i++) { double q = 1 - t * t; q = std::sqrt(q > 0 ? q : 0); t = t / std::sqrt(2 * (1 + q)); k *= 2; } double z = t * t; return k * t * (1 + z * (1.0 / 6 + z * (3.0 / 40 + z * (15.0 / 336 + z * (105.0 / 3456 + z * (945.0 / 42240)))))); }

// ---------------------------------------------------------------- what is next to what
struct Edges { // a directed edge -> the corner across from it, and which corner of its triangle the edge starts at
	std::vector<u64> k; std::vector<u32> v; std::vector<u8> r; u32 mask = 0;
	void make(const std::vector<u32> &I) { u32 s = 16; while (s < I.size() * 2 + 8) s <<= 1; k.assign(s, ~0ull); v.assign(s, 0); r.assign(s, 0); mask = s - 1; for (size_t t = 0; t + 2 < I.size(); t += 3) for (int q = 0; q < 3; q++) put(I[t + q], I[t + (q + 1) % 3], I[t + (q + 2) % 3], q); }
	static u32 h(u64 q) { q *= 0x9E3779B97F4A7C15ull; return u32(q >> 32); }
	void put(u32 a, u32 b, u32 c, int q) { u64 e = (u64(a) << 32) | b; u32 i = h(e) & mask; while (k[i] != ~0ull && k[i] != e) i = (i + 1) & mask; k[i] = e; v[i] = c; r[i] = u8(q); }
	int find(u32 a, u32 b) const { u64 q = (u64(a) << 32) | b; u32 i = h(q) & mask; while (k[i] != ~0ull) { if (k[i] == q) return int(i); i = (i + 1) & mask; } return -1; }
};
struct Rank { // which numbers have not been used yet, and how many of them lie before a place
	std::vector<i32> t; std::vector<u8> seen; int n = 0;
	void size(int N, const std::vector<u8> *may) { n = N; t.assign(N + 1, 0); seen.assign(N, 0); for (int i = 1; i <= N; i++) { if (!may || (*may)[i - 1]) t[i] += 1; else seen[i - 1] = 1; int j = i + (i & -i); if (j <= N) t[j] += t[i]; } }
	int below(int i) const { int s = 0; for (; i > 0; i -= i & -i) s += t[i]; return s; }
	void use(int i) { if (seen[i]) return; seen[i] = 1; for (i++; i <= n; i += i & -i) t[i]--; }
	int at(int r) const { int p = 0, b = 1; while (b * 2 <= n) b *= 2; for (; b; b >>= 1) if (p + b <= n && t[p + b] <= r) { p += b; r -= t[p]; } return p < n ? p : n - 1; }
};
static const u8 N1[3] = {1, 2, 0}, N2[3] = {2, 0, 1};
struct Adj { std::vector<u32> at, tri; int find(const std::vector<u32> &I, u32 a, u32 b) const { for (u32 q = at[a]; q < at[a + 1]; q++) { u32 c = tri[q], t = c / 3 * 3; if (I[t + N1[c - t]] == b) return int(c); } return -1; } // the corner at a of the triangle that goes from a to b
	void make(const std::vector<u32> &I, int N) { at.assign(N + 1, 0); for (u32 v : I) at[v + 1]++; for (int i = 0; i < N; i++) at[i + 1] += at[i]; tri.resize(I.size()); std::vector<u32> p(at.begin(), at.end() - 1); for (size_t i = 0; i < I.size(); i++) tri[p[I[i]]++] = u32(i); } };

// ---------------------------------------------------------------- the triangles
// The importer sorts triangles so that corners are used again soon, and then numbers the corners in the order it first meets them, from the coarsest version to the finest.
struct TriM { Bit open[8][8][4], shut[2][4], same[2], none[4]; Sym<4> rot[2][4], kind[3][4], sel[8]; Num rec[2], fresh[8], seen; };
struct Open { u32 a, b, x; u8 k; }; // an edge that somebody may still fit against: from a to b, what lies on the near side of it, and which corner of that triangle a was
template <bool E> struct Tris {
	static const int F = 32, W = 48; Coder<E> &c; TriM &m; int N; const Edges *prev; u32 &next; Open op[W]; u32 fv[F]; int no = 0, nv = 0, psel = 0, lastnew = 0, pk = 0; Rank rk; std::vector<u8> deg; std::vector<i8> pos;
	Tris(Coder<E> &c_, TriM &m_, int N_, const Edges *p, u32 &n) : c(c_), m(m_), N(N_), prev(p), next(n) { rk.size(N, nullptr); deg.assign(N, 0); pos.assign(N, -1); }
	void pushv(u32 v) { int i = pos[v]; if (i < 0) { if (nv < F) nv++; else pos[fv[F - 1]] = -1; i = nv - 1; } for (; i > 0; i--) { fv[i] = fv[i - 1]; pos[fv[i]] = i8(i); } fv[0] = v; pos[v] = 0; }
	void drop(int i) { for (no--; i < no; i++) op[i] = op[i + 1]; }
	void add(u32 a, u32 b, u32 x, int k) { for (int i = 0; i < no; i++) if (op[i].a == b && op[i].b == a && op[i].x != x) { } if (no == W) no--; for (int i = no; i > 0; i--) op[i] = op[i - 1]; op[0] = {a, b, x, u8(k)}; no++; }
	u32 clip(i64 v) const { return v < 0 ? 0 : (v >= N ? N - 1 : u32(v)); }
	u32 vert(u32 v, int where, u32 a, u32 b, i64 pg) {
		int kind = 0, r = 0; if (E) kind = pos[v] >= 0 ? 0 : (v == next ? 1 : (rk.seen[v] ? 3 : 2)); if (E && !kind) r = pos[v];
		TAG(1); kind = c.pick(m.kind[where][pk], kind); pk = kind; TAG(2 + kind);
		if (kind == 0) { r = int(num(c, m.rec[where > 1], u32(r))); v = r < nv ? fv[r] : 0; } else if (kind == 1) v = clip(next);
		else if (kind == 2) { u32 B[4] = {u32(lastnew), a, b, clip(pg)}; int sel = 0; i32 d = 0;
			if (E) { int x = rk.below(v), bs = 1 << 30; for (int q = 0; q < (where > 1 ? 4 : 1); q++) { int e = x - rk.below(B[q]), k = len_(e < 0 ? -e : e) * 4 + (q != psel) * 5; if (k < bs) { bs = k; sel = q; d = e; } } }
			if (where > 1) psel = sel = c.pick(m.sel[psel], sel); d = snum(c, m.fresh[(where > 1 ? 0 : 4) + sel], d); if (!E) v = rk.at(rk.below(B[sel]) + d); lastnew = v;
		} else { u32 o = where ? a : u32(lastnew); v = clip(i64(o) + snum(c, m.seen, E ? i32(v) - i32(o) : 0)); }
		return v;
	}
	void took(u32 v) { if (v >= next) next = v + 1; rk.use(v); if (deg[v] < 255) deg[v]++; }
	void run(std::vector<u32> &I) {
		static const double C[17] = {0, .779, .791, .789, .981, .843, .726, .847, .882, .867, .799, .642, .613, .6, .568, .372, .234}, L[9] = {.6, .1, .1, .15, .3, .5, .75, .8, .8}; int pr = 0, pn = 0;
		for (size_t t = 0; t + 2 < I.size(); t += 3) { u32 *T = &I[t]; int ord[W]; double sc[W]; int n = 0;
			// the edges it might fit against, likeliest first
			for (int i = 0; i < no; i++) { const Open &o = op[i]; int p = pos[o.a], q = pos[o.b]; if (p < 0 || q < 0) continue; double s = C[p < 16 ? p + 1 : 0] + C[q < 16 ? q + 1 : 0] + L[std::min<int>(deg[o.a], 8)] + L[std::min<int>(deg[o.b], 8)]; int j = n++; for (; j > 0 && sc[j - 1] < s; j--) { sc[j] = sc[j - 1]; ord[j] = ord[j - 1]; } sc[j] = s; ord[j] = i; }
			int at = -1, r = 0; if (E) for (int j = 0; j < n && at < 0; j++) for (int q = 0; q < 3; q++) if (op[ord[j]].a == T[q] && op[ord[j]].b == T[(q + 1) % 3]) { at = j; r = q; break; }
			TAG(6); if (n && c.bit(m.none[pn], at < 0)) { at = -1; pn = 1; } else if (n) { pn = 0; int j = 0; for (; j < n - 1; j++) { double g = sc[j] - sc[j + 1]; int gi = g < .02 ? 0 : (g < .1 ? 1 : (g < .3 ? 2 : 3)); const Open &o = op[ord[j]]; int nw = std::min(ord[j], 6) + (o.k == 9); if (c.bit(m.open[std::min(j, 7)][nw][gi], at == j)) break; } at = j; } else at = -1;
			if (at >= 0) { Open o = op[ord[at]]; drop(ord[at]); int f = prev ? prev->find(o.a, o.b) : -1, cx = f >= 0 ? prev->r[f] : 3; TAG(7); r = c.pick(m.rot[f >= 0][o.k], r); if (r > 2) r = 2; (void)cx; pr = r; TAG(8);
				// the third corner closes a gap, or stands where it stood in the coarser version, or is somebody recent, or new
				u32 v = E ? T[(r + 2) % 3] : 0; int xb = -1, xa = -1; for (int i = 0; i < no; i++) { if (op[i].a == o.b && xb < 0 && op[i].b != o.a) xb = i; if (op[i].b == o.a && xa < 0 && op[i].a != o.b) xa = i; } bool got = false; int both = xa >= 0 && xb >= 0 && op[xb].b == op[xa].a;
				if (f >= 0 && c.bit(m.same[both], E ? prev->v[f] == v : 0)) { v = prev->v[f]; got = true; }
				if (!got && xb >= 0) { int s = std::min<int>(deg[o.b], 7) / 2; if (c.bit(m.shut[both][s], E ? op[xb].b == v : 0)) { v = op[xb].b; got = true; } }
				if (!got && xa >= 0 && !both) { int s = std::min<int>(deg[o.a], 7) / 2; if (c.bit(m.shut[both][s], E ? op[xa].a == v : 0)) { v = op[xa].a; got = true; } }
				if (!got) v = vert(v, 2, o.a, o.b, i64(o.a) + o.b - o.x); T[r] = o.a; T[(r + 1) % 3] = o.b; T[(r + 2) % 3] = v;
			} else { u32 a = vert(T[0], 0, 0, 0, 0); if (!E) T[0] = a; took(T[0]); u32 b = vert(T[1], 1, a, a, a); T[1] = b; took(b); u32 v = vert(T[2], 2, a, b, a); T[2] = v; took(v); deg[a]--; deg[b]--; deg[v]--; }
			for (int q = 0; q < 3; q++) { u32 a = T[q], b = T[(q + 1) % 3]; took(a); bool shut = false; for (int i = 0; i < no; i++) if (op[i].a == a && op[i].b == b) { drop(i); shut = true; break; } (void)shut; bool open = at < 0 || q != r; if (open) add(b, a, T[(q + 2) % 3], q); }
			pushv(T[2]); pushv(T[1]); pushv(T[0]); }
	}
};

// ---------------------------------------------------------------- how the triangles join up
// Walks over the surface from triangle to triangle, and names the corners in the order it meets them. Which triangle came first in the file is not told here.
struct WalkM { Bit there[2][3][4], ends[3][3], same[2], right[2][9][2], left[2][9][2], old[2][3], near_[2][2], way[2][2]; Sym<4> rot[2][4][4], turn[4]; Num step, back, far_, seed[2]; };
struct Gate { u32 a, b, x; i32 nx, pv; u8 k, h, on; }; // an edge that waits for its other triangle: from a to b, with x behind it, and its neighbours round the hole
template <bool E> struct Walk {
	Coder<E> &c; WalkM &m; std::vector<u32> &T; const std::vector<u32> *I; u32 &count; const std::vector<u32> *fI; const Adj *fadj; const std::vector<V3> *D; const std::vector<u8> *rim; int L; std::vector<u32> *name, *rank; // I: the triangles, for packing. fI: the version before this one, which was finer. name: from the file's numbers to ours. rank: which of ours each of the file's triangles became
	std::vector<Gate> G; std::vector<std::array<u32, 2>> gf; std::vector<u8> deg, gone; std::vector<u32> stack, mark; Edges own; i32 lseed = 0; u32 tick = 0;
	i32 gate(u32 a, u32 b, u32 x, int k, int h, u32 fa, u32 fb) { G.push_back({a, b, x, -1, -1, u8(k), u8(h), 1}); if (E) gf.push_back({fa, fb}); stack.push_back(u32(G.size() - 1)); return i32(G.size() - 1); }
	void join(int a, int b) { if (a >= 0) G[a].nx = b; if (b >= 0) G[b].pv = a; }
	bool met(u32 v) const { return v < deg.size() && deg[v]; }
	void touch(u32 v) { if (v >= deg.size()) deg.resize(size_t(v) + 256, 0); if (deg[v] < 255) deg[v]++; }
	i32 seek(u32 a, u32 b) { u64 q = (u64(a) << 32) | b; u32 i = Edges::h(q) & own.mask; while (own.k[i] != ~0ull) { if (own.k[i] == q && !gone[own.v[i]]) return i32(own.v[i]) * 3 + own.r[i]; i = (i + 1) & own.mask; } return -1; }
	u32 safe(i64 v) const { return v < 0 || v >= i64(count) ? 0 : u32(v); }
	u32 fresh(u32 v, const V3 *g, u32 a, u32 b) { // somebody this version has not met yet
		if (!L) { u32 n = count++; if (E) (*name)[v] = n; return n; } u32 want = E ? (*name)[v] : 0; if (!g) { want = safe(i64(lseed) + snum(c, m.seed[0], E ? i32(want) - lseed : 0)); lseed = i32(want); return want; } // pieces come in much the same order in every version
		i32 cand[40]; double dd[40]; int k = 0, n = 0, at = 0; u32 ring[40]; if (mark.size() < count) mark.assign(count, 0); tick++; const std::vector<u32> &F = *fI; auto put = [&](u32 z) { if (k >= 40 || mark[z] == tick) return; mark[z] = tick; ring[k++] = z; if (met(z)) return; V3 d = (*D)[z] - *g; double x = dot(d, d); int j = n++; for (; j > 0 && dd[j - 1] > x; j--) { dd[j] = dd[j - 1]; cand[j] = cand[j - 1]; } dd[j] = x; cand[j] = i32(z); };
		put(a); put(b); while (at < k && at < 8) { u32 r = ring[at++]; for (u32 q = fadj->at[r]; q < fadj->at[r + 1]; q++) { u32 o = fadj->tri[q], t = o / 3 * 3, j = o - t; put(F[t + N1[j]]); put(F[t + N2[j]]); } }
		int r = -1; if (E) for (int i = 0; i < n; i++) if (cand[i] == i32(want)) { r = i; break; } r = int(num(c, m.far_, u32(r + 1))) - 1; if (r >= 0) return r < n ? cand[r] : 0; return safe(num(c, m.seed[1], want));
	}
	u32 any(u32 v, const u32 *by) { int o = c.bit(m.old[L][2], E ? (*name)[v] != ~0u && met((*name)[v]) : 0); if (o) return safe(i64(count) - 1 - num(c, m.back, E ? count - 1 - (*name)[v] : 0)); if (L && by) { V3 g = (*D)[*by]; return fresh(v, &g, *by, *by); } return fresh(v, nullptr, 0, 0); }
	void run(size_t n) { // n: how many triangles
		if (E) { gone.assign(n, 0); rank->assign(n, 0); u32 s = 16; while (s < n * 6 + 8) s <<= 1; own.k.assign(s, ~0ull); own.v.assign(s, 0); own.r.assign(s, 0); own.mask = s - 1; for (size_t t = 0; t < n; t++) for (int q = 0; q < 3; q++) { u64 e = (u64((*I)[t * 3 + q]) << 32) | (*I)[t * 3 + N1[q]]; u32 i = Edges::h(e) & own.mask; while (own.k[i] != ~0ull) i = (i + 1) & own.mask; own.k[i] = e; own.v[i] = u32(t); own.r[i] = u8(q); } }
		T.assign(n * 3, 0); G.reserve(n * 2 + 16); size_t done = 0, first = 0; int pe = 0; while (done < n) { int cur = -1; TAG(25 + L * 10);
			{ int best = -1, seen = 0, dead = 0; for (size_t i = stack.size(); i-- > 0 && seen < 8;) { const Gate &g = G[stack[i]]; if (!g.on) { dead++; continue; } seen++; int da = deg[g.a], db = deg[g.b], k = (da < 6 ? da : 6) + (db < 6 ? db : 6) + 6 * (da >= 5 || db >= 5); if (k > best) { best = k; cur = int(stack[i]); } } if (dead > 24) { size_t w = 0; for (u32 g : stack) if (G[g].on) stack[w++] = g; stack.resize(w); } } // beside corners that are nearly closed first
			if (cur < 0) { TAG(26 + L * 10); u32 *o = &T[done * 3], f[3] = {0, 0, 0}; if (E) { while (gone[first]) first++; gone[first] = 1; (*rank)[first] = u32(done); for (int q = 0; q < 3; q++) f[q] = (*I)[first * 3 + q]; } for (int q = 0; q < 3; q++) { o[q] = any(f[q], q ? &o[q - 1] : nullptr); touch(o[q]); }
				i32 g[3]; for (int q = 0; q < 3; q++) g[q] = gate(o[N1[q]], o[q], o[N2[q]], q, 3, f[N1[q]], f[q]); join(g[0], g[2]); join(g[2], g[1]); join(g[1], g[0]); done++; continue; }
			Gate &g = G[cur]; u32 a = g.a, b = g.b; i32 hit = E ? seek(gf[cur][0], gf[cur][1]) : 0; TAG(20 + L * 10); int f = L ? fadj->find(*fI, a, b) : -1; u32 fv = 0; int fr = 0; if (f >= 0) { u32 t = f / 3 * 3; fr = int(f - t); fv = (*fI)[t + N2[fr]]; }
			int ea = c.bit(L ? m.ends[f >= 0 ? 0 : (fadj->find(*fI, b, a) >= 0 ? 1 : 2)][(*rim)[a] + (*rim)[b]] : m.there[L][pe][g.h], E ? hit >= 0 : 0); pe = ea; if (!ea) { g.on = 0; continue; }
			u32 fo = 0, wo = 0; int r = 0; if (E) { u32 t = u32(hit) / 3; r = hit % 3; gone[t] = 1; (*rank)[t] = u32(done); fo = (*I)[t * 3 + N2[r]]; wo = (*name)[fo]; } int n1 = g.nx, p1 = g.pv; bool ra = n1 >= 0 && n1 != cur && G[n1].on, la = p1 >= 0 && p1 != cur && G[p1].on; u32 x = ra ? G[n1].b : 0, y = la ? G[p1].a : 0; bool both = ra && la && x == y; u32 o = 0; bool got = false;
			TAG(21 + L * 10); if (f >= 0 && c.bit(m.same[0], E ? wo == fv : 0)) { o = fv; got = true; }
			TAG(22 + L * 10); if (!got && la) { if (c.bit(m.left[L][std::min<int>(deg[a], 8)][both], E ? wo == y : 0)) { o = y; got = true; } }
			if (!got && ra && !both) { if (c.bit(m.right[L][std::min<int>(deg[b], 8)][both], E ? wo == x : 0)) { o = x; got = true; } }
			TAG(23 + L * 10); if (!got) { if (c.bit(m.old[L][both], E ? met(wo) : 0)) { // met before, but not beside this gap: further round it, or somewhere else
					int st = 0; if (E) { int q = cur, z = cur; for (int i = 1; i <= 40; i++) { if (q >= 0) q = G[q].nx; if (z >= 0) z = G[z].pv; if (q >= 0 && G[q].b == wo) { st = i; break; } if (z >= 0 && G[z].a == wo) { st = -i; break; } } } if (c.bit(m.near_[L][0], st != 0)) { st = snum(c, m.step, st); int q = cur; for (int i = 0; i < std::abs(st) && q >= 0; i++) q = st > 0 ? G[q].nx : G[q].pv; o = q < 0 ? 0 : (st > 0 ? G[q].b : G[q].a); } else o = safe(i64(count) - 1 - num(c, m.back, E ? count - 1 - wo : 0));
				} else { TAG(24 + L * 10); V3 w = {0, 0, 0}; if (L) w = (*D)[a] + (*D)[b] - (*D)[g.x]; o = fresh(fo, &w, a, b); } }
			TAG(27 + L * 10); r = c.pick(f >= 0 && fv == o ? m.turn[fr] : m.rot[L][g.k][g.h], r); if (r > 2) r = 2; u32 *q = &T[done * 3]; q[r] = a; q[N1[r]] = b; q[N2[r]] = o; done++; touch(a); touch(b); touch(o);
			bool R = ra && o == x, Lf = la && o == y; int h = (r - g.k + 3) % 3; g.on = 0; int before = p1, after = n1; if (R) { G[n1].on = 0; after = G[n1].nx; } if (Lf) { G[p1].on = 0; before = G[p1].pv; } u32 fa = E ? gf[cur][0] : 0, fb = E ? gf[cur][1] : 0; int g1 = -1, g2 = -1;
			if (!R) g2 = gate(o, b, a, N1[r], h, fo, fb); if (!Lf) g1 = gate(a, o, b, N2[r], h, fa, fo); if (g1 >= 0 && g2 >= 0) { join(before, g1); join(g1, g2); join(g2, after); } else if (g1 >= 0) { join(before, g1); join(g1, after); } else if (g2 >= 0) { join(before, g2); join(g2, after); } else join(before, after); }
	}
};
// ---------------------------------------------------------------- and in what order the importer put them: play its game again, and say only where it had a choice
struct SortM { Bit first[2], pick[8]; Num jump, idx; };
template <bool E> static void sorted(Coder<E> &c, SortM &m, const std::vector<u32> &T, u32 N, std::vector<u32> &O) { // O: which of ours comes when
	static const float CS[17] = {0.f, 0.779f, 0.791f, 0.789f, 0.981f, 0.843f, 0.726f, 0.847f, 0.882f, 0.867f, 0.799f, 0.642f, 0.613f, 0.600f, 0.568f, 0.372f, 0.234f}, LS[9] = {0.f, 0.995f, 0.713f, 0.450f, 0.404f, 0.059f, 0.005f, 0.147f, 0.006f};
	u32 n = u32(T.size() / 3); if (!E) O.assign(n, 0); if (!n) return; std::vector<u32> cnt(N, 0), off(N + 1, 0), dat(T.size()); for (u32 v : T) cnt[v]++; for (u32 v = 0; v < N; v++) off[v + 1] = off[v] + cnt[v]; { std::vector<u32> p(off.begin(), off.end() - 1); for (size_t i = 0; i < T.size(); i++) dat[p[T[i]]++] = u32(i / 3); }
	std::vector<float> vs(N), ts(n); std::vector<u8> out(n, 0); for (u32 v = 0; v < N; v++) vs[v] = CS[0] + LS[std::min(cnt[v], 8u)]; for (u32 t = 0; t < n; t++) ts[t] = vs[T[t * 3]] + vs[T[t * 3 + 1]] + vs[T[t * 3 + 2]];
	u32 h1[40], h2[40], *cache = h1, *nc = h2; size_t cc = 0; u32 cursor = 0, cand[256]; int k = 0; for (u32 i = 0; i < n; i++) { u32 t = 0, want = E ? O[i] : 0; bool ok = false;
		if (k == 1) { ok = c.bit(m.first[0], E ? want == cand[0] : 0) != 0; t = cand[0]; } else if (k > 1) { u32 j = 0; if (E) while (j < u32(k) && cand[j] != want) j++; j = num(c, m.idx, j); if (j < u32(k)) { ok = true; t = cand[j]; } }
		if (!ok) { while (cursor < n && out[cursor]) cursor++; if (c.bit(m.first[1], E ? want == cursor : 0)) t = cursor; else t = u32(i64(cursor) + snum(c, m.jump, E ? i32(want) - i32(cursor) : 0)); if (t >= n) t = n - 1; }
		if (!E) O[i] = t; out[t] = 1; const u32 *q = &T[t * 3]; ts[t] = 0; size_t w = 0; nc[w++] = q[0]; nc[w++] = q[1]; nc[w++] = q[2]; for (size_t j = 0; j < cc; j++) { u32 v = cache[j]; nc[w] = v; w += (v != q[0]) & (v != q[1]) & (v != q[2]); } std::swap(cache, nc); cc = w > 16 ? 16 : w;
		for (int j = 0; j < 3; j++) { u32 v = q[j], *a = &dat[off[v]]; for (u32 z = 0; z < cnt[v]; z++) if (a[z] == t) { for (u32 y = z + 1; y < cnt[v]; y++) a[y - 1] = a[y]; cnt[v]--; break; } }
		k = 0; float best = 0; for (size_t j = 0; j < w; j++) { u32 v = cache[j]; if (!cnt[v]) continue; float sc = CS[j >= 16 ? 0 : j + 1] + LS[std::min(cnt[v], 8u)], df = sc - vs[v]; vs[v] = sc; const u32 *a = &dat[off[v]]; bool mine = false; for (u32 z = 0; z < cnt[v]; z++) { float x = ts[a[z]] + df; ts[a[z]] = x; if (x > best) { best = x; k = 0; cand[k++] = a[z]; mine = true; } else if (mine && x == best && k < 256) cand[k++] = a[z]; } } }
}

// ---------------------------------------------------------------- one surface of a mesh, unpicked
enum { PF = 1, PQ = 2, NR = 4, TA = 8, CO = 16, U1 = 32, U2 = 64, SK = 128 }; // places as floats or as sixteen bits, and which of the rest it has
struct Surf {
	u32 N = 0, has = 0; double box[6] = {0, 0, 0, 1, 1, 1}, scale[4] = {0, 0, 0, 0}; std::vector<u32> P, uv, uv2; std::vector<u16> A, nr, ta, sk; std::vector<u8> co; std::vector<std::vector<u32>> I; double K[2][3] = {{0}}; // A: the fourth number beside a packed place, which is an angle
	std::vector<V3> D, W; // places as they are predicted, and places as they are
	std::vector<u32> order, when; std::vector<i32> ref; std::vector<u8> how; Adj adj; std::vector<u32> nat; std::vector<i32> nls, over, body; std::shared_ptr<Surf> own; std::vector<std::vector<u32>> O; // own: the same with our numbers. O: which of our triangles comes when
	V3 world(V3 d) const { return has & PQ ? V3{box[0] + d.x / 65535 * box[3], box[1] + d.y / 65535 * box[4], box[2] + d.z / 65535 * box[5]} : d; }
	V3 place(u32 v) const { return has & PQ ? V3{double(P[v * 3]), double(P[v * 3 + 1]), double(P[v * 3 + 2])} : V3{f_of(P[v * 3]), f_of(P[v * 3 + 1]), f_of(P[v * 3 + 2])}; }
	u32 flip(u32 x) const { return has & PQ ? 65535 - x : x ^ 0x80000000u; }
};
struct Near { const i32 *v = nullptr; int n = 0; };
static inline void near_(const Surf &s, u32 v, Near &r) { r.v = s.nls.data() + s.nat[v]; r.n = int(s.nat[v + 1] - s.nat[v]); } // the neighbours that are known already, the latest first
static void around(Surf &s) { // order and when are known. over: what lies across from each corner, on the far side of the edge
	const std::vector<u32> &I = s.I[0]; u32 N = s.N; s.adj.make(I, N); s.over.assign(I.size(), -1); for (u32 c = 0; c < I.size(); c++) { u32 t = c / 3 * 3, k = c - t; int f = s.adj.find(I, I[t + N2[k]], I[t + N1[k]]); if (f >= 0) { u32 t2 = f / 3 * 3; s.over[c] = i32(I[t2 + N2[f - t2]]); } }
	s.nat.assign(N + 1, 0); s.nls.clear(); s.nls.reserve(N * 3); for (u32 v = 0; v < N; v++) { i32 b[24]; int n = 0; for (u32 q = s.adj.at[v]; q < s.adj.at[v + 1]; q++) { u32 c = s.adj.tri[q], t = c / 3 * 3, k = c - t; for (u32 z : {I[t + N1[k]], I[t + N2[k]]}) if (s.when[z] < s.when[v]) { int i = 0; while (i < n && b[i] != i32(z)) i++; if (i == n && n < 24) { for (; i > 0 && s.when[b[i - 1]] < s.when[z]; i--) b[i] = b[i - 1]; b[i] = i32(z); n++; } } } s.nls.insert(s.nls.end(), b, b + n); s.nat[v + 1] = u32(s.nls.size()); }
}

// ---------------------------------------------------------------- where everything is
struct PosM { FloatM f[3][2]; Num q[3][2][16]; Bit eq[3][8]; Sym<4> how[27]; Num rk[2], ref[2]; };
static void twins(Surf &s) { // the packer has to know first who stands where somebody else does, or opposite to them
	u32 N = s.N, z = 16; while (z < N * 2) z <<= 1; std::vector<i32> h(z, -1); s.ref.assign(N, 0); s.how.assign(N, 0); auto H = [&](u32 a, u32 b, u32 c) { u64 q = a * 0x9E3779B97F4A7C15ull ^ b * 0xC2B2AE3D27D4EB4Full ^ c * 0x165667B19E3779F9ull; return u32(q >> 29) & (z - 1); };
	auto find = [&](u32 a, u32 b, u32 c) { u32 i = H(a, b, c); while (h[i] >= 0) { const u32 *q = &s.P[h[i] * 3]; if (q[0] == a && q[1] == b && q[2] == c) return h[i]; i = (i + 1) & (z - 1); } return -1; };
	for (u32 v : s.order) { const u32 *q = &s.P[v * 3]; int r = find(q[0], q[1], q[2]); if (r >= 0) { s.ref[v] = r; s.how[v] = 1; continue; } r = find(s.flip(q[0]), q[1], q[2]); if (r >= 0) { s.ref[v] = r; s.how[v] = 2; } u32 i = H(q[0], q[1], q[2]); while (h[i] >= 0) i = (i + 1) & (z - 1); h[i] = v; }
}
template <bool E> static void places(Coder<E> &c, PosM &m, Surf &s) {
	const std::vector<u32> &I = s.I[0]; u32 N = s.N; if (E) twins(s); else { s.P.assign(N * 3, 0); s.ref.assign(N, 0); s.how.assign(N, 0); } s.D.resize(N); bool fl = s.has & PF; FloatS fs[3][2]; int qe[3][2] = {{8, 8}, {8, 8}, {8, 8}}; int last = -1, ph = 0, lref = 0, pq[3] = {0, 0, 0}; Near nr;
	for (u32 v : s.order) { near_(s, v, nr); V3 g = {0, 0, 0}, s1 = {0, 0, 0}; int n = 0; for (int i = 0; i < nr.n; i++) s1 = s1 + s.D[nr.v[i]];
		for (u32 q = s.adj.at[v]; q < s.adj.at[v + 1]; q++) { u32 o = s.adj.tri[q], t = o / 3 * 3, k = o - t, a = I[t + N1[k]], b = I[t + N2[k]]; if (s.when[a] >= s.when[v] || s.when[b] >= s.when[v]) continue; i32 x = s.over[o]; if (x < 0 || s.when[x] >= s.when[v]) continue; g = g + s.D[a] + s.D[b] - s.D[x]; n++; }
		int cl = n ? 1 : 0; if (n) g = {g.x / n, g.y / n, g.z / n}; else if (nr.n) g = {s1.x / nr.n, s1.y / nr.n, s1.z / nr.n}; else if (last >= 0) g = s.D[last];
		int hn[2] = {0, 0}; for (int i = 0; i < nr.n; i++) if (s.how[nr.v[i]]) hn[s.how[nr.v[i]] - 1]++; int how = c.pick(m.how[std::min(hn[0], 2) + 3 * std::min(hn[1], 2) + 9 * ph], s.how[v]); if (how > 2) how = 0; ph = how; s.how[v] = u8(how);
		if (how) { // it is most likely next to whoever my neighbours share a place with, and nearest to the guess
			int cand[64], k = 0; double dd[64]; for (int i = 0; i < nr.n; i++) if (s.how[nr.v[i]] == how) { u32 r = s.ref[nr.v[i]]; for (u32 q = s.adj.at[r]; q < s.adj.at[r + 1] && k < 60; q++) { u32 t = s.adj.tri[q] / 3 * 3, j = s.adj.tri[q] - t; for (int o = 1; o < 3; o++) { u32 z = I[t + (j + o) % 3]; if (s.when[z] < s.when[v]) { int e = 0; while (e < k && cand[e] != int(z)) e++; if (e == k) cand[k++] = z; } } } }
			for (int i = 0; i < k; i++) { V3 d = s.D[cand[i]]; if (how == 2) d.x = fl ? -d.x : 65535 - d.x; d = d - g; dd[i] = dot(d, d); }
			for (int i = 1; i < k; i++) { int a = cand[i]; double x = dd[i]; int j = i; for (; j > 0 && dd[j - 1] > x; j--) { cand[j] = cand[j - 1]; dd[j] = dd[j - 1]; } cand[j] = a; dd[j] = x; }
			int at = 63; if (E) for (int i = 0; i < k; i++) { const u32 *a = &s.P[cand[i] * 3], *b = &s.P[v * 3]; if (a[1] == b[1] && a[2] == b[2] && (how == 2 ? s.flip(a[0]) : a[0]) == b[0]) { at = i; break; } }
			at = int(num(c, m.rk[how - 1], E && at < 63 ? at + 1 : 0)) - 1; if (at < 0) at = 63; int r = at < 63 ? (at < k ? cand[at] : 0) : lref + snum(c, m.ref[how - 1], E ? s.ref[v] - lref : 0); if (r < 0 || r >= int(N)) r = 0; s.ref[v] = r; lref = r; s.P[v * 3] = how == 2 ? s.flip(s.P[r * 3]) : s.P[r * 3]; s.P[v * 3 + 1] = s.P[r * 3 + 1]; s.P[v * 3 + 2] = s.P[r * 3 + 2];
		} else for (int d = 0; d < 3; d++) { double gd = d == 0 ? g.x : (d == 1 ? g.y : g.z); u32 &x = s.P[v * 3 + d]; u32 z = nr.n ? s.P[nr.v[0] * 3 + d] : (last >= 0 ? s.P[last * 3 + d] : 0); int e = c.bit(m.eq[d][pq[d]], E ? x == z : 0); pq[d] = ((pq[d] << 1) | e) & 7; if (e) { x = z; continue; }
			if (fl) x = fcode(c, m.f[d][cl], fs[d][cl], x, gd); else { i32 p = gd < 0 ? 0 : (gd > 65535 ? 65535 : i32(gd + .5)); i32 o = snum(c, m.q[d][cl][std::min(qe[d][cl], 15)], E ? i32(x) - p : 0); x = u32(p + o); qe[d][cl] = mean_(qe[d][cl], o); } }
		s.D[v] = s.place(v); last = v; }
	s.W.resize(N); for (u32 v = 0; v < N; v++) s.W[v] = s.world(s.D[v]);
}

// ---------------------------------------------------------------- which way it faces
struct NrmM { Num d[7][16]; Bit same[3][4], pick[4]; };
static void face(const Surf &s, std::vector<V3> &own, std::vector<V3> &all, std::vector<u32> &root) { // the sum of the triangles round a corner, and round every corner that stands there
	u32 N = s.N; own.assign(N, V3{0, 0, 0}); all.assign(N, V3{0, 0, 0}); root.resize(N); for (u32 v : s.order) root[v] = s.how[v] == 1 ? root[s.ref[v]] : v; const std::vector<u32> &I = s.I[0];
	for (size_t t = 0; t + 2 < I.size(); t += 3) { V3 a = s.W[I[t]], n = cross(s.W[I[t + 2]] - a, s.W[I[t + 1]] - a); for (int q = 0; q < 3; q++) { u32 v = I[t + q]; own[v] = own[v] + n; all[root[v]] = all[root[v]] + n; } }
}
template <bool E> static void facing(Coder<E> &c, NrmM &m, Surf &s) {
	u32 N = s.N; if (!E) s.nr.assign(N * 2, 0); std::vector<V3> own, all; std::vector<u32> root; face(s, own, all, root); int pp = 0, ps[3] = {0, 0, 0}, me[2] = {4, 4};
	for (u32 v : s.order) { u16 *q = &s.nr[v * 2]; int h = s.how[v]; if (h) { const u16 *r = &s.nr[s.ref[v] * 2]; i32 x = r[0], y = r[1]; if (h == 2) { V3 k = unoct(r[0] / 65535.0, r[1] / 65535.0); k.x = -k.x; double a, b; oct(k, a, b); x = i32(a * 65535 + .5); y = i32(b * 65535 + .5); }
			int o = c.bit(m.same[h][ps[h]], E ? (ab(q[0] - x) < 3 && ab(q[1] - y) < 3) : 0); ps[h] = o; if (o) { for (int d = 0; d < 2; d++) { i32 w = d ? y : x; q[d] = u16(w + snum(c, m.d[4 + h][d], E ? q[d] - w : 0)); } continue; } }
		double a, b, a2, b2; oct(own[v], a, b); oct(all[root[v]], a2, b2); i32 p[2][2] = {{q16(a), q16(b)}, {q16(a2), q16(b2)}}; int k = 0; if (p[0][0] != p[1][0] || p[0][1] != p[1][1]) { if (E) k = ab(q[0] - p[1][0]) + ab(q[1] - p[1][1]) < ab(q[0] - p[0][0]) + ab(q[1] - p[0][1]); k = c.bit(m.pick[pp], k); pp = k; }
		for (int d = 0; d < 2; d++) { i32 e = snum(c, m.d[d][std::min(me[d], 15)], E ? q[d] - p[k][d] : 0); q[d] = u16(p[k][d] + e); me[d] = mean_(me[d], e); } }
}

// ---------------------------------------------------------------- the body that most people share underneath: where each corner of it lies on the skin's picture, and which bones move it
struct Common { std::vector<u32> uv; std::vector<u16> sk; std::vector<u32> cell, item; static const int W = 128; std::vector<u8> prior[2];
	static int at(double x) { int i = int(std::floor(x * W)); return i < 0 ? 0 : (i >= W ? W - 1 : i); }
	void index() { size_t n = uv.size() / 2; cell.assign(W * W + 1, 0); item.resize(n); for (size_t i = 0; i < n; i++) cell[at(f_of(uv[i * 2 + 1])) * W + at(f_of(uv[i * 2])) + 1]++; for (int i = 0; i < W * W; i++) cell[i + 1] += cell[i]; std::vector<u32> p(cell.begin(), cell.end() - 1); for (size_t i = 0; i < n; i++) item[p[at(f_of(uv[i * 2 + 1])) * W + at(f_of(uv[i * 2]))]++] = u32(i); }
	int about(double u, double v, i32 *out) const { int cu = at(u), cv = at(v), n = 0; double dd[24]; for (int R = 0; R < 5; R++) { if (R > 1 && n >= 5) break; for (int y = cv - R; y <= cv + R; y++) for (int x = cu - R; x <= cu + R; x++) { if (x < 0 || y < 0 || x >= W || y >= W || std::max(std::abs(x - cu), std::abs(y - cv)) != R) continue; for (u32 q = cell[y * W + x]; q < cell[y * W + x + 1]; q++) { u32 i = item[q]; double a = f_of(uv[i * 2]) - u, b = f_of(uv[i * 2 + 1]) - v, d = a * a + b * b; int j = n < 24 ? n++ : (dd[23] > d ? 23 : -1); if (j < 0) continue; for (; j > 0 && dd[j - 1] > d; j--) { dd[j] = dd[j - 1]; out[j] = out[j - 1]; } dd[j] = d; out[j] = i32(i); } } } return n; }
};

// ---------------------------------------------------------------- texture coordinates: often only a place, flattened
struct UvM { Bit twin[3][4], body[8]; Num who; Sym<8> sel[8][8]; Num ulp[2][4], q[2][2][16]; FloatM f[2][2]; };
template <bool E> static void coords(Coder<E> &c, UvM &m, Surf &s, std::vector<u32> &U, const std::vector<V3> &nn, const double *sc, const Common *B) {
	u32 N = s.N; if (!E) U.assign(N * 2, 0); bool fl = s.has & PF; int pt[3] = {0, 0, 0}, ps[2] = {0, 0}, last = -1, qe[2][2] = {{6, 6}, {6, 6}}; FloatS fs[2][2]; Near nr; const std::vector<u32> &I = s.I[0]; bool sh = B && fl && (s.has & SK) && !B->uv.empty(); int pb = 0; if (sh) s.body.assign(N, -1); auto val = [&](u32 v, int d) { return fl ? double(f_of(U[v * 2 + d])) : double(U[v * 2 + d]); };
	for (u32 v : s.order) { u32 *x = &U[v * 2]; int h = s.how[v]; if (h) { const u32 *r = &U[s.ref[v] * 2]; int o = c.bit(m.twin[h][pt[h]], E ? x[0] == r[0] && x[1] == r[1] : 0); pt[h] = o; if (o) { x[0] = r[0]; x[1] = r[1]; if (sh) s.body[v] = s.body[s.ref[v]]; last = v; continue; } }
		V3 n = nn[v]; double an[3] = {ab(n.x), ab(n.y), ab(n.z)}; int ax = an[0] >= an[1] && an[0] >= an[2] ? 0 : (an[1] >= an[2] ? 1 : 2); near_(s, v, nr); double g[2] = {0, 0}; int k = 0;
		for (u32 q = s.adj.at[v]; q < s.adj.at[v + 1]; q++) { u32 o = s.adj.tri[q], t = o / 3 * 3, j = o - t, a = I[t + N1[j]], b = I[t + N2[j]]; if (s.when[a] >= s.when[v] || s.when[b] >= s.when[v]) continue; i32 z = s.over[o]; if (z < 0 || s.when[z] >= s.when[v]) continue; for (int d = 0; d < 2; d++) g[d] += val(a, d) + val(b, d) - val(z, d); k++; }
		int cl = k ? 1 : 0; if (k) { g[0] /= k; g[1] /= k; } else if (nr.n) { for (int i = 0; i < nr.n; i++) for (int d = 0; d < 2; d++) g[d] += val(nr.v[i], d); g[0] /= nr.n; g[1] /= nr.n; } else if (last >= 0) for (int d = 0; d < 2; d++) g[d] = val(last, d);
		if (sh) { i32 cd[24]; int n2 = 0, j = 0; if (E || pb) n2 = B->about(g[0], g[1], cd); if (E) { j = -1; for (int i = 0; i < n2; i++) if (B->uv[cd[i] * 2] == x[0] && B->uv[cd[i] * 2 + 1] == x[1]) { j = i; break; } if (j < 0) for (size_t i = 0; i < B->uv.size(); i += 2) if (B->uv[i] == x[0] && B->uv[i + 1] == x[1]) { j = 24 + int(i / 2); break; } }
			int on = c.bit(m.body[pb], j >= 0); if (!E && on && !pb) n2 = B->about(g[0], g[1], cd); pb = (pb * 2 + on) & 7; if (on) { j = int(num(c, m.who, u32(j))); i32 e = j < 24 ? (j < n2 ? cd[j] : 0) : j - 24; if (size_t(e) * 2 >= B->uv.size()) e = 0; s.body[v] = e; x[0] = B->uv[e * 2]; x[1] = B->uv[e * 2 + 1]; last = v; continue; } }
		double w[3] = {s.W[v].x, s.W[v].y, s.W[v].z}; for (int d = 0; d < 2; d++) { double pr[3]; i64 pk[3]; i64 X = E ? (fl ? fkey(x[d]) : i64(x[d])) : 0; for (int a = 0; a < 3; a++) { pr[a] = w[a] * s.K[d][a]; if (fl) pk[a] = fkey(b_of(float(pr[a]))); else pk[a] = q16(sc[d] != 0 ? pr[a] / sc[d] + .5 : pr[a]); }
			int want = 4; if (E) { i64 bd = fl ? 9 : 5; for (int a = 0; a < 3; a++) if (s.K[d][a] != 0 && !(fl && x[d] == 0x80000000u)) { i64 e = X - pk[a]; if (e < 0) e = -e; if (e < bd) { bd = e; want = a; } } if (want == 4 && nr.n && U[nr.v[0] * 2 + d] == x[d]) want = 3; if (want == 4 && last >= 0 && U[last * 2 + d] == x[d]) want = 5; }
			want = c.pick(m.sel[ps[d]][ax * 2 + d], want); ps[d] = want; if (want < 3) { X = pk[want] + snum(c, m.ulp[d][want], E ? i32(X - pk[want]) : 0); x[d] = fl ? fbits(X) : u32(X); } else if (want == 3) x[d] = nr.n ? U[nr.v[0] * 2 + d] : 0; else if (want == 5) x[d] = last >= 0 ? U[last * 2 + d] : 0;
			else if (fl) x[d] = fcode(c, m.f[d][cl], fs[d][cl], x[d], g[d]); else { i32 p = g[d] < 0 ? 0 : (g[d] > 65535 ? 65535 : i32(g[d] + .5)), e = snum(c, m.q[d][cl][std::min(qe[d][cl], 15)], E ? i32(x[d]) - p : 0); x[d] = u32(p + e); qe[d][cl] = mean_(qe[d][cl], e); } }
		last = v; }
}

// ---------------------------------------------------------------- which way is along, worked out the way the importer works it out
struct TanM { Num d[2][16]; Bit sg[4], pick[2]; };
struct Along { std::vector<V3> own[2], all[2]; std::vector<u32> root; std::vector<u8> sg; };
static void along(const Surf &s, const std::vector<V3> &nn, const std::vector<u32> &key, Along &r) { // key: two words that say which way a corner faces, as stored
	u32 N = s.N; for (int i = 0; i < 2; i++) { r.own[i].assign(N, V3{0, 0, 0}); r.all[i].assign(N, V3{0, 0, 0}); } r.root.resize(N); r.sg.assign(N, 0); bool fl = s.has & PF; auto uv = [&](u32 v, int d) { return fl ? double(f_of(s.uv[v * 2 + d])) : (s.scale[d] != 0 ? (s.uv[v * 2 + d] / 65535.0 - .5) * s.scale[d] : s.uv[v * 2 + d] / 65535.0); };
	{ u32 z = 16; while (z < N * 2) z <<= 1; std::vector<i32> h(z, -1); for (u32 v = 0; v < N; v++) { u64 q = 1469598103934665603ull; for (u32 w : {s.P[v * 3], s.P[v * 3 + 1], s.P[v * 3 + 2], key[v], s.uv[v * 2], s.uv[v * 2 + 1]}) q = (q ^ w) * 1099511628211ull; for (u32 i = u32(q >> 20) & (z - 1);; i = (i + 1) & (z - 1)) { if (h[i] < 0) { h[i] = v; r.root[v] = v; break; } u32 o = h[i]; if (!memcmp(&s.P[o * 3], &s.P[v * 3], 12) && key[o] == key[v] && s.uv[o * 2] == s.uv[v * 2] && s.uv[o * 2 + 1] == s.uv[v * 2 + 1]) { r.root[v] = o; break; } } } }
	const std::vector<u32> &I = s.I[0]; for (size_t t = 0; t + 2 < I.size(); t += 3) { u32 k[3] = {I[t], I[t + 2], I[t + 1]}; V3 p[3] = {s.W[k[0]], s.W[k[1]], s.W[k[2]]}, d1 = p[1] - p[0], d2 = p[2] - p[0]; double u1 = uv(k[1], 0) - uv(k[0], 0), v1 = uv(k[0], 1) - uv(k[1], 1), u2 = uv(k[2], 0) - uv(k[0], 0), v2 = uv(k[0], 1) - uv(k[2], 1), det = u1 * v2 - v1 * u2; if (det == 0) continue; int g = det > 0; V3 e = d1 * v2 - d2 * v1; double l = std::sqrt(dot(e, e)); if (!(l > 0)) continue; e = e * ((g ? 1.0 : -1.0) / l);
		for (int q = 0; q < 3; q++) { u32 a = k[q]; V3 n = nn[a], w = e - n * dot(e, n); double sl = std::sqrt(dot(w, w)); V3 e1 = p[(q + 1) % 3] - p[q], e2 = p[(q + 2) % 3] - p[q]; e1 = e1 - n * dot(e1, n); e2 = e2 - n * dot(e2, n); double dl = std::sqrt(dot(e1, e1) * dot(e2, e2)), wt = acos_a(dl == 0 ? 0 : dot(e1, e2) / dl) * (sl == 0 ? 0 : 1 / sl) * dl; w = w * wt; r.own[g][a] = r.own[g][a] + w; r.all[g][r.root[a]] = r.all[g][r.root[a]] + w; r.sg[a] |= 1 << g; } }
}
template <bool E> static void tangents(Coder<E> &c, TanM &m, Surf &s, const std::vector<V3> &nn) {
	u32 N = s.N; if (!E) s.ta.assign(N * 2, 0); std::vector<u32> key(N); for (u32 v = 0; v < N; v++) key[v] = u32(s.nr[v * 2]) << 16 | s.nr[v * 2 + 1]; Along r; along(s, nn, key, r); int ps = 0, pp = 0, me[2] = {4, 4};
	for (u32 v : s.order) { u16 *q = &s.ta[v * 2]; int g = r.sg[v] == 2 ? 1 : (r.sg[v] == 1 ? 0 : ps), o = c.bit(m.sg[r.sg[v]], E ? int(q[1] >= 32767) == g : 0) ? g : !g; ps = o; i32 p[2][2]; for (int k = 0; k < 2; k++) { V3 w = k ? r.all[o][r.root[v]] : r.own[o][v]; double a, b; oct(dot(w, w) > 0 ? unit(w) : V3{1, 0, 0}, a, b); if (b < 1.0 / 32767) b = 1.0 / 32767; b = b * .5 + .5; if (!o) b = 1 - b; p[k][0] = q16(a); p[k][1] = q16(b); }
		int k = 0; if (p[0][0] != p[1][0] || p[0][1] != p[1][1]) { if (E) k = ab(q[0] - p[1][0]) + ab(q[1] - p[1][1]) < ab(q[0] - p[0][0]) + ab(q[1] - p[0][1]); k = c.bit(m.pick[pp], k); pp = k; }
		for (int d = 0; d < 2; d++) { i32 e = snum(c, m.d[d][std::min(me[d], 15)], E ? i32(q[d]) - p[k][d] : 0); q[d] = u16(p[k][d] + e); me[d] = mean_(me[d], e); } }
}

// ---------------------------------------------------------------- things that only take a few values: whole words, by who has them
template <int W> struct FewM { Bit same[8]; Num idx, fresh[W * 2]; };
template <bool E, int W, class G, class S> static void few(Coder<E> &c, FewM<W> &m, const Surf &s, G get, S set) {
	typedef std::array<u32, W> T; std::vector<T> pal; Near nr; int last = -1, ps = 0; for (u32 v : s.order) { T x{}, r{}; if (E) x = get(v); int ref = s.how[v] ? s.ref[v] : -1; if (ref < 0) { near_(s, v, nr); ref = nr.n ? nr.v[0] : last; } if (ref >= 0) r = get(ref);
		int o = c.bit(m.same[ps], E ? x == r : 0); ps = (ps * 2 + o) & 7; if (o) x = r; else { u32 i = 0; if (E) while (i < pal.size() && pal[pal.size() - 1 - i] != x) i++; i = num(c, m.idx, E ? (i < pal.size() ? i + 1 : 0) : 0); if (i && i <= pal.size()) { x = pal[pal.size() - i]; pal.erase(pal.end() - i); } else for (int w = 0; w < W; w++) { u32 hi = num(c, m.fresh[w * 2], x[w] >> 16), lo = num(c, m.fresh[w * 2 + 1], x[w] & 65535); x[w] = hi << 16 | (lo & 65535); } if (pal.size() < 4096) pal.push_back(x); } if (!E) set(v, x); last = v; }
}
struct ShadeM { Num d[20]; };
template <bool E> static void shade(Coder<E> &c, ShadeM &m, Surf &s) { // how much light gets in: like the neighbours'
	Near nr; int last = -1, me = 3; for (u32 v : s.order) { near_(s, v, nr); int a = 0, n = nr.n; for (int i = 0; i < n; i++) a += s.co[nr.v[i] * 4 + 3]; if (s.how[v]) { a = s.co[s.ref[v] * 4 + 3]; n = 1; } int p = n ? (a + n / 2) / n : (last >= 0 ? s.co[last * 4 + 3] : 128), cx = s.how[v] ? 8 + s.how[v] * 4 + std::min(me, 3) : std::min(me, 7); u8 &x = s.co[v * 4 + 3]; i32 e = snum(c, m.d[cx], E ? int(x) - p : 0); x = u8(p + e); me = mean_(me, e); last = v; }
}

// ---------------------------------------------------------------- who moves it
struct SkinM { Bit same[3][8], nset[2], body[4]; Num pal, w[4][17], bone; };
template <bool E> static void skins(Coder<E> &c, SkinM &m, Surf &s, const Common *B) {
	u32 N = s.N; if (!E) s.sk.assign(N * 8, 0); std::vector<std::array<u16, 4>> sets; std::vector<u16> mir(65536); for (int i = 0; i < 65536; i++) mir[i] = u16(i); int ps[3] = {0, 0, 0}, me[4] = {8, 8, 8, 8}, last = -1; Near nr;
	int pb = 0; for (u32 v : s.order) { u16 *x = &s.sk[v * 8]; int h = s.how[v]; if (!s.body.empty() && s.body[v] >= 0) { const u16 *q = &B->sk[size_t(s.body[v]) * 8]; int o = c.bit(m.body[pb], E ? !memcmp(x, q, 16) : 0); pb = (pb * 2 + o) & 3; if (o) { memcpy(x, q, 16); last = v; continue; } } near_(s, v, nr); int ref = h ? s.ref[v] : (nr.n ? nr.v[0] : last); u16 r[8] = {0}; if (ref >= 0) { memcpy(r, &s.sk[ref * 8], 16); if (h == 2) for (int i = 0; i < 4; i++) r[i] = mir[r[i]]; }
		int o = c.bit(m.same[h][ps[h]], E ? !memcmp(x, r, 16) : 0); ps[h] = (ps[h] * 2 + o) & 7; if (o) { memcpy(x, r, 16); last = v; continue; }
		std::array<u16, 4> b{}; if (E) memcpy(b.data(), x, 8); if (c.bit(m.nset[h ? 1 : 0], E ? !memcmp(x, r, 8) : 0)) memcpy(b.data(), r, 8); else { u32 i = 0; if (E) while (i < sets.size() && sets[sets.size() - 1 - i] != b) i++; i = num(c, m.pal, E ? (i < sets.size() ? i + 1 : 0) : 0); if (i && i <= sets.size()) { size_t j = sets.size() - i; b = sets[j]; sets.erase(sets.begin() + j); } else for (int q = 0; q < 4; q++) b[q] = u16(num(c, m.bone, b[q])); sets.push_back(b); } memcpy(x, b.data(), 8);
		if (h == 2) { const u16 *a = &s.sk[ref * 8]; for (int i = 0; i < 4; i++) mir[a[i]] = x[i]; }
		int left = 65535; for (int q = 0; q < 4; q++) { i64 sum = 0; int n = 0; for (int i = 0; i < nr.n && i < 6; i++) { const u16 *a = &s.sk[nr.v[i] * 8]; for (int j = 0; j < 4; j++) if (a[j] == b[q]) sum += a[j + 4]; n++; } int p = n && !h ? int(sum / n) : r[q + 4]; if (q == 3 || p > left) p = left; i32 e = snum(c, m.w[q][std::min(me[q], 16)], E ? int(x[q + 4]) - p : 0); x[q + 4] = u16(p + e); left -= x[q + 4]; if (left < 0) left = 0; me[q] = mean_(me[q], e); } last = v; }
}

// ---------------------------------------------------------------- a direction and what lies along it, kept as a turn about an axis (packed places only)
struct TurnM { Num d[3][16]; Bit sg[4], tw[4]; Sym<4> pick; };
static void turn(V3 n, V3 t, i32 *o, bool pos) { // the engine's _get_axis_angle
	n = unit(n); t = unit(t); V3 b = unit(cross(n, t)); double r01 = t.y, r02 = t.z, r10 = b.x, r12 = b.z, r20 = n.x, r21 = n.y, tr = t.x + b.y + n.z; V3 ax; double an; double x = r21 - r12, y = r02 - r20, z = r10 - r01, k = std::sqrt(x * x + y * y + z * z);
	if (ab(x) < 1e-5 && ab(y) < 1e-5 && ab(z) < 1e-5) { if (ab(tr - 3) < 3e-5) { ax = {0, 1, 0}; an = 0; } else { double xx = (t.x + 1) / 2, yy = (b.y + 1) / 2, zz = (n.z + 1) / 2, xy = (r01 + r10) / 4, xz = (r02 + r20) / 4, yz = (r12 + r21) / 4; const double h = 0.7071067811865476; if (xx > yy && xx > zz) { if (xx < 1e-5) ax = {0, h, h}; else { double q = std::sqrt(xx); ax = {q, xy / q, xz / q}; } } else if (yy > zz) { if (yy < 1e-5) ax = {h, 0, h}; else { double q = std::sqrt(yy); ax = {xy / q, q, yz / q}; } } else { if (zz < 1e-5) ax = {h, h, 0}; else { double q = std::sqrt(zz); ax = {xz / q, yz / q, q}; } } an = 1; } }
	else { if (k < 1e-5) k = 1; ax = {x / k, y / k, z / k}; an = acos_b((tr - 1) / 2) / 3.14159265358979323846; }
	double a, e; oct(ax, a, e); o[0] = q16(a); o[1] = q16(e); double w = pos ? an * .5 + .5 : (1 - an) * .5; if (pos) { if (w < .500008) w = .500008; if (w > 1) w = 1; } else { if (w < 0) w = 0; if (w > .49999) w = .49999; } o[2] = q16(w);
}
template <bool E> static void turns(Coder<E> &c, TurnM &m, Surf &s) { // places and coordinates are known. it needs a guess at both directions
	u32 N = s.N; if (!E) { s.nr.assign(N * 2, 0); s.A.assign(N, 0); } std::vector<V3> own, all; std::vector<u32> root; face(s, own, all, root); std::vector<V3> n0(N), n1(N); for (u32 v = 0; v < N; v++) { n0[v] = unit(own[v]); n1[v] = unit(all[root[v]]); }
	Along r[2]; std::vector<u32> key(N, 0); along(s, n0, key, r[0]); along(s, n1, key, r[1]); int ps = 0, pp = 0, pt = 0, me[3] = {6, 6, 6}, last = -1; Near nr;
	for (u32 v : s.order) { u16 q[3]; if (E) { q[0] = s.nr[v * 2]; q[1] = s.nr[v * 2 + 1]; q[2] = s.A[v]; } near_(s, v, nr); int z = nr.n ? nr.v[0] : last; // the same as beside it, as on anything flat
		int o = c.bit(m.tw[pt], E ? z >= 0 && s.nr[z * 2] == q[0] && s.nr[z * 2 + 1] == q[1] && s.A[z] == q[2] : 0); pt = (pt * 2 + o) & 3; if (o) { if (z >= 0) { q[0] = s.nr[z * 2]; q[1] = s.nr[z * 2 + 1]; q[2] = s.A[z]; } }
		else { int sg = r[0].sg[v], g = sg == 2 ? 1 : (sg == 1 ? 0 : ps), b = c.bit(m.sg[sg], E ? int(q[2] >= 32767) == g : 0) ? g : !g; ps = b; i32 p[4][3]; int bd = 1 << 30, k = 0; if (!E) k = c.pick(m.pick, 0); for (int i = E ? 0 : k; i < (E ? 4 : k + 1); i++) { const Along &a = r[i & 1]; V3 n = i & 1 ? n1[v] : n0[v], w = i & 2 ? a.all[b][a.root[v]] : a.own[b][v]; w = w - n * dot(w, n); if (!(dot(w, w) > 0)) w = {1, 0, 0}; turn(n, w, p[i], b); if (E) { int d = 0; for (int j = 0; j < 3; j++) d += int(ab(q[j] - p[i][j])); if (d < bd) { bd = d; k = i; } } }
			if (E) k = c.pick(m.pick, k); (void)pp; for (int d = 0; d < 3; d++) { i32 e = snum(c, m.d[d][std::min(me[d], 15)], E ? i32(q[d]) - p[k][d] : 0); q[d] = u16(p[k][d] + e); me[d] = mean_(me[d], e); } }
		s.nr[v * 2] = q[0]; s.nr[v * 2 + 1] = q[1]; s.A[v] = q[2]; last = v; }
}

struct MeshM { Bit rule; TriM tri[2]; WalkM walk; SortM sort[2]; PosM pos; NrmM nrm; UvM uv; TanM tan; FewM<2> uv2; FewM<1> rgb; ShadeM ao; SkinM skin; TurnM turn; };
template <class T> static void carry(std::vector<T> &to, const std::vector<T> &from, const std::vector<u32> &name, int w, bool back) { if (from.empty()) return; to.resize(from.size()); for (size_t v = 0; v < name.size(); v++) for (int i = 0; i < w; i++) { if (back) to[v * w + i] = from[name[v] * w + i]; else to[name[v] * w + i] = from[v * w + i]; } }
static void dress(Surf &to, const Surf &from, const std::vector<u32> &name, bool back) { carry(to.P, from.P, name, 3, back); carry(to.uv, from.uv, name, 2, back); carry(to.uv2, from.uv2, name, 2, back); carry(to.A, from.A, name, 1, back); carry(to.nr, from.nr, name, 2, back); carry(to.ta, from.ta, name, 2, back); carry(to.sk, from.sk, name, 8, back); carry(to.co, from.co, name, 4, back); }
static bool numbers(const std::vector<std::vector<u32>> &T, const std::vector<std::vector<u32>> &O, u32 N, std::vector<u32> &id) { // the importer's numbers: in the order it meets them, from the coarsest version to the finest
	id.assign(N, ~0u); u32 n = 0; for (size_t l = T.size(); l-- > 0;) for (u32 t : O[l]) for (int q = 0; q < 3; q++) { u32 &x = id[T[l][t * 3 + q]]; if (x == ~0u) x = n++; } return n == N;
}
template <bool E> static void looks(Coder<E> &c, MeshM &m, Surf &s, const Common *B) { // everything but the triangles
	TAG(10); places(c, m.pos, s); TAG(11); std::vector<V3> nn(s.N, V3{0, 0, 1});
	if ((s.has & NR) && (s.has & PF)) { facing(c, m.nrm, s); for (u32 v = 0; v < s.N; v++) nn[v] = unoct(s.nr[v * 2] / 65535.0, s.nr[v * 2 + 1] / 65535.0); } else if (s.has & PQ) { std::vector<V3> own, all; std::vector<u32> root; face(s, own, all, root); for (u32 v = 0; v < s.N; v++) nn[v] = unit(own[v]); }
	TAG(12); if (s.has & U1) coords(c, m.uv, s, s.uv, nn, s.scale, B); TAG(13); if (s.has & TA) tangents(c, m.tan, s, nn); TAG(14); if ((s.has & PQ) && (s.has & NR)) turns(c, m.turn, s);
	TAG(15); if (s.has & U2) { if (!E) s.uv2.assign(s.N * 2, 0); few<E, 2>(c, m.uv2, s, [&](u32 v) { return std::array<u32, 2>{s.uv2[v * 2], s.uv2[v * 2 + 1]}; }, [&](u32 v, const std::array<u32, 2> &x) { s.uv2[v * 2] = x[0]; s.uv2[v * 2 + 1] = x[1]; }); }
	TAG(16); if (s.has & CO) { if (!E) s.co.assign(s.N * 4, 0); few<E, 1>(c, m.rgb, s, [&](u32 v) { return std::array<u32, 1>{u32(s.co[v * 4]) << 16 | u32(s.co[v * 4 + 1]) << 8 | s.co[v * 4 + 2]}; }, [&](u32 v, const std::array<u32, 1> &x) { s.co[v * 4] = u8(x[0] >> 16); s.co[v * 4 + 1] = u8(x[0] >> 8); s.co[v * 4 + 2] = u8(x[0]); }); shade(c, m.ao, s); }
	TAG(17); if (s.has & SK) skins(c, m.skin, s, B); TAG(0);
}
static bool regular(const Surf &s) { std::vector<u8> in(s.N, 0); for (u32 v : s.I[0]) in[v] = 1; u32 n = 0; std::vector<u8> met(s.N, 0); for (size_t l = s.I.size(); l-- > 0;) for (u32 v : s.I[l]) { if (!in[v]) return false; if (!met[v]) { if (v != n) return false; met[v] = 1; n++; } } return n == s.N; }
template <bool E> static void surface(Coder<E> &c, MeshM &m, Surf &s, const Common *B) { // Not E: N, has, box, scale, K and the sizes of I are filled in already
	int rule = c.bit(m.rule, E ? regular(s) : 0); size_t nl = s.I.size(); u32 N = s.N;
	if (!rule) { Edges rough; u32 next = 0; for (size_t l = nl; l-- > 0;) { Tris<E> t(c, m.tri[l > 0], N, l + 1 < nl ? &rough : nullptr, next); t.run(s.I[l]); if (l) rough.make(s.I[l]); }
		s.order.clear(); s.when.assign(N, ~0u); for (u32 v : s.I[0]) if (s.when[v] == ~0u) { s.when[v] = u32(s.order.size()); s.order.push_back(v); } for (u32 v = 0; v < N; v++) if (s.when[v] == ~0u) { s.when[v] = u32(s.order.size()); s.order.push_back(v); } around(s); looks(c, m, s, B); return; }
	s.own = std::make_shared<Surf>(); Surf &o = *s.own; o.N = N; o.has = s.has; memcpy(o.box, s.box, sizeof o.box); memcpy(o.scale, s.scale, sizeof o.scale); memcpy(o.K, s.K, sizeof o.K); o.I.resize(nl); s.O.resize(nl); std::vector<u32> name(E ? N : 0, ~0u), id; u32 count = 0;
	{ Walk<E> w{c, m.walk, o.I[0], &s.I[0], count, nullptr, nullptr, nullptr, nullptr, 0, &name, &s.O[0]}; w.run(s.I[0].size() / 3); } if (count != N) { count = N; for (u32 &v : o.I[0]) if (v >= N) v = 0; }
	if (E) dress(o, s, name, false); o.order.resize(N); for (u32 v = 0; v < N; v++) o.order[v] = v; o.when = o.order; TAG(5); around(o); looks(c, m, o, B); TAG(5);
	Adj fa = o.adj; std::vector<u8> rim(N, 0); auto brim = [&](const std::vector<u32> &I) { std::fill(rim.begin(), rim.end(), 0); for (size_t t = 0; t < I.size(); t += 3) for (int q = 0; q < 3; q++) if (fa.find(I, I[t + N1[q]], I[t + q]) < 0) rim[I[t + q]] = rim[I[t + N1[q]]] = 1; };
	for (size_t l = 1; l < nl; l++) { TAG(5); if (l > 1) fa.make(o.I[l - 1], N); brim(o.I[l - 1]); Walk<E> w{c, m.walk, o.I[l], &s.I[l], count, &o.I[l - 1], &fa, &o.D, &rim, 1, &name, &s.O[l]}; w.run(s.I[l].size() / 3); }
	TAG(3); for (size_t l = 0; l < nl; l++) { std::vector<u32> Q; if (E) { Q = s.O[l]; } sorted(c, m.sort[0], o.I[l], N, E ? Q : s.O[l]); } TAG(6);
	if (!E) { numbers(o.I, s.O, N, id); for (u32 &x : id) if (x >= N) x = 0; for (size_t l = 0; l < nl; l++) for (size_t i = 0; i < s.O[l].size(); i++) for (int q = 0; q < 3; q++) s.I[l][i * 3 + q] = id[o.I[l][s.O[l][i] * 3 + q]]; dress(s, o, id, false); } TAG(0);
}
// the shape that only casts a shadow: every place kept once, the same triangles, put in order by the same rule
template <bool E> static bool shadow(Coder<E> &c, MeshM &m, const Surf &s, Surf &t) { // packing: false if it is not that
	if (!s.own) return false; const Surf &o = *s.own; size_t nl = o.I.size(); std::vector<u32> cls(o.N), rep; { u32 z = 16; while (z < o.N * 2) z <<= 1; std::vector<i32> h(z, -1); auto nz = [&](u32 x) { return (o.has & PF) && x == 0x80000000u ? 0 : x; }; for (u32 v = 0; v < o.N; v++) { u32 a = nz(o.P[v * 3]), b = nz(o.P[v * 3 + 1]), k = nz(o.P[v * 3 + 2]); u32 i = u32((a * 0x9E3779B97F4A7C15ull ^ b * 0xC2B2AE3D27D4EB4Full ^ k * 0x165667B19E3779F9ull) >> 29) & (z - 1); for (;; i = (i + 1) & (z - 1)) { if (h[i] < 0) { h[i] = i32(rep.size()); cls[v] = u32(rep.size()); rep.push_back(v); break; } const u32 *q = &o.P[rep[h[i]] * 3]; if (nz(q[0]) == a && nz(q[1]) == b && nz(q[2]) == k) { cls[v] = h[i]; break; } } } }
	u32 M = u32(rep.size()); std::vector<std::vector<u32>> T(nl), O(nl); for (size_t l = 0; l < nl; l++) { T[l].resize(o.I[l].size()); for (size_t i = 0; i < T[l].size(); i++) T[l][i] = cls[o.I[l][i]]; }
	if (E) { if (t.N != M || t.I.size() != nl) return false; std::vector<u32> back(M, ~0u); { std::vector<std::array<u32, 4>> a(M), b(M); for (u32 i = 0; i < M; i++) { const u32 *q = &o.P[rep[i] * 3], *r = &t.P[i * 3]; a[i] = {q[0], q[1], q[2], i}; b[i] = {r[0], r[1], r[2], i}; } std::sort(a.begin(), a.end()); std::sort(b.begin(), b.end()); for (u32 i = 0; i < M; i++) { if (a[i][0] != b[i][0] || a[i][1] != b[i][1] || a[i][2] != b[i][2]) return false; back[b[i][3]] = a[i][3]; } }
		for (size_t l = 0; l < nl; l++) { if (t.I[l].size() != T[l].size()) return false; size_t n = T[l].size() / 3; std::vector<std::array<u32, 4>> a(n), b(n); for (size_t i = 0; i < n; i++) { a[i] = {T[l][i * 3], T[l][i * 3 + 1], T[l][i * 3 + 2], u32(i)}; b[i] = {back[t.I[l][i * 3]], back[t.I[l][i * 3 + 1]], back[t.I[l][i * 3 + 2]], u32(i)}; } std::sort(a.begin(), a.end()); std::sort(b.begin(), b.end()); O[l].resize(n); for (size_t i = 0; i < n; i++) { for (int q = 0; q < 3; q++) if (a[i][q] != b[i][q]) return false; O[l][b[i][3]] = a[i][3]; } }
		std::vector<u32> id; if (!numbers(T, O, M, id)) return false; for (u32 i = 0; i < M; i++) if (id[back[i]] != i) return false; }
	TAG(4); for (size_t l = 0; l < nl; l++) sorted(c, m.sort[1], T[l], M, O[l]); TAG(0); if (!E) { std::vector<u32> id; numbers(T, O, M, id); t.N = M; t.P.resize(M * 3); for (u32 i = 0; i < M; i++) if (id[i] < M) for (int d = 0; d < 3; d++) t.P[id[i] * 3 + d] = o.P[rep[i] * 3 + d]; t.I.resize(nl); for (size_t l = 0; l < nl; l++) { t.I[l].resize(T[l].size()); for (size_t i = 0; i < O[l].size(); i++) for (int q = 0; q < 3; q++) t.I[l][i * 3 + q] = id[T[l][O[l][i] * 3 + q]]; } }
	return true;
}
}
