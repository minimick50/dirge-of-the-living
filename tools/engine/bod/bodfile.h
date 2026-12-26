// A whole Godot resource: its meshes go through bodpack.h, and what is left through zstd.
#pragma once
#include "bodpack.h"
#include "bodsound.h"
#include "bodtex.h"
#include <zstd.h>
namespace bod {
struct Span { u32 at = 0, size = 0; };
struct Desc { u32 has = 0, N = 0, isz = 2; int of = -1; u32 box = 0, scale = 0; Span vtx, att, skn; std::vector<Span> idx; i32 K[2][3] = {{0}}; }; // of: the surface that this one is only the shadow of
struct HeadM { Num n[16], gap[8]; Bit f[8]; };
static inline u32 vsize(u32 h) { return h & PF ? (h & NR ? 20 : 12) : (h & NR ? 12 : 8); }
static inline u32 asize(u32 h) { u32 u = h & PF ? 8 : 4; return (h & CO ? 4 : 0) + (h & U1 ? u : 0) + (h & U2 ? u : 0); }
template <bool E> static void head(Coder<E> &c, HeadM &m, std::vector<Desc> &D) {
	u32 n = num(c, m.n[0], u32(D.size())); if (!E) D.resize(n); u32 end = 0, ph = 0; for (Desc &d : D) { d.has = c.bit(m.f[0], E ? d.has == ph : 0) ? ph : num(c, m.n[1], d.has); ph = d.has; d.N = num(c, m.n[2], d.N); d.isz = c.bit(m.f[1], d.isz == 4) ? 4 : 2; d.of = int(num(c, m.n[3], u32(d.of + 1))) - 1; u32 k = num(c, m.n[4], u32(d.idx.size())); if (!E) d.idx.resize(k);
		auto place = [&](Span &s, u32 size, int g) { s.size = size; if (!size) return; s.at = u32(i64(end) + snum(c, m.gap[g], E ? i32(s.at - end) : 0)); end = s.at + size; };
		place(d.vtx, d.N * vsize(d.has), 0); place(d.skn, d.has & SK ? d.N * 16 : 0, 1); place(d.att, d.N * asize(d.has), 2); for (size_t i = 0; i < d.idx.size(); i++) { u32 t = num(c, m.n[5 + (i > 0)], E ? d.idx[i].size / d.isz / 3 : 0); place(d.idx[i], t * 3 * d.isz, i ? 4 : 3); }
		if ((d.has & PQ) && d.of < 0) { d.box = u32(i64(end) + snum(c, m.gap[5], E ? i32(d.box - end) : 0)); d.scale = u32(i64(end) + snum(c, m.gap[6], E ? i32(d.scale - end) : 0)); }
		if ((d.has & U1) && d.of < 0) for (int i = 0; i < 6; i++) { i32 &k2 = d.K[i / 3][i % 3]; k2 = snum(c, m.n[8 + i], k2); } }
}
static inline u32 g32(const u8 *p) { u32 v; memcpy(&v, p, 4); return v; }
static inline u16 g16(const u8 *p) { u16 v; memcpy(&v, p, 2); return v; }
static inline void p32(u8 *p, u32 v) { memcpy(p, &v, 4); }
static inline void p16(u8 *p, u32 v) { u16 x = u16(v); memcpy(p, &x, 2); }
template <bool PUT> static void move(Surf &s, const Desc &d, u8 *R) { // between the file's order and ours
	u32 N = d.N; auto w32 = [&](u8 *p, u32 &v) { if (PUT) v = g32(p); else p32(p, v); }; auto w16 = [&](u8 *p, u16 &v) { if (PUT) v = g16(p); else p16(p, v); };
	if (PUT) { s.N = N; s.has = d.has; s.P.resize(N * 3); if (d.has & NR) s.nr.resize(N * 2); if (d.has & TA) s.ta.resize(N * 2); if (d.has & PQ) s.A.assign(N, 0); if (d.has & CO) s.co.resize(N * 4); if (d.has & U1) s.uv.resize(N * 2); if (d.has & U2) s.uv2.resize(N * 2); if (d.has & SK) s.sk.resize(N * 8); }
	u8 *p = R + d.vtx.at; for (u32 v = 0; v < N; v++) { if (d.has & PF) for (int i = 0; i < 3; i++) w32(p + v * 12 + i * 4, s.P[v * 3 + i]); else { for (int i = 0; i < 3; i++) { if (PUT) s.P[v * 3 + i] = g16(p + v * 8 + i * 2); else p16(p + v * 8 + i * 2, s.P[v * 3 + i]); } if (d.has & NR) w16(p + v * 8 + 6, s.A[v]); else if (!PUT) p16(p + v * 8 + 6, 0); } }
	p += N * (d.has & PF ? 12 : 8); if (d.has & NR) { u32 st = d.has & TA ? 8 : 4; for (u32 v = 0; v < N; v++) { w16(p + v * st, s.nr[v * 2]); w16(p + v * st + 2, s.nr[v * 2 + 1]); if (d.has & TA) { w16(p + v * st + 4, s.ta[v * 2]); w16(p + v * st + 6, s.ta[v * 2 + 1]); } } }
	u32 st = asize(d.has); p = R + d.att.at; for (u32 v = 0; st && v < N; v++) { u8 *q = p + v * st; if (d.has & CO) { if (PUT) memcpy(&s.co[v * 4], q, 4); else memcpy(q, &s.co[v * 4], 4); q += 4; } for (int k = 0; k < 2; k++) if (d.has & (k ? U2 : U1)) { std::vector<u32> &U = k ? s.uv2 : s.uv; for (int i = 0; i < 2; i++) { if (d.has & PF) { w32(q, U[v * 2 + i]); q += 4; } else { if (PUT) U[v * 2 + i] = g16(q); else p16(q, U[v * 2 + i]); q += 2; } } } }
	if (d.has & SK) { p = R + d.skn.at; for (u32 i = 0; i < N * 8; i++) w16(p + i * 2, s.sk[i]); }
	if (PUT) s.I.resize(d.idx.size()); for (size_t l = 0; l < d.idx.size(); l++) { p = R + d.idx[l].at; u32 n = d.idx[l].size / d.isz; if (PUT) s.I[l].resize(n); for (u32 i = 0; i < n; i++) if (d.isz == 4) w32(p + i * 4, s.I[l][i]); else if (PUT) s.I[l][i] = g16(p + i * 2); else p16(p + i * 2, s.I[l][i]); }
}
static void frame(Surf &s, const Desc &d, const u8 *R) { if (d.has & PQ) { for (int i = 0; i < 6; i++) s.box[i] = f_of(g32(R + d.box + i * 4)); for (int i = 0; i < 4; i++) s.scale[i] = f_of(g32(R + d.scale + i * 4)); } for (int i = 0; i < 6; i++) s.K[i / 3][i % 3] = d.K[i / 3][i % 3] / 100000.0; }
static std::vector<Span> holes(const std::vector<Desc> &D) { std::vector<Span> H; for (const Desc &d : D) { for (const Span *s : {&d.vtx, &d.att, &d.skn}) if (s->size) H.push_back(*s); for (const Span &s : d.idx) if (s.size) H.push_back(s); } std::sort(H.begin(), H.end(), [](const Span &a, const Span &b) { return a.at < b.at; }); return H; }
struct FileM { HeadM head; MeshM mesh; };
// ---------------------------------------------------------------- what lies in common.bod, once, for everybody
struct Shared { Common body; Heads heads; std::vector<u8> dict, mesh[2], ogg[2]; bool ok = false; }; // the last two: where the statistics start from, for things and for people, for voices and for the rest
template <class M> static void begin_(M &m, const std::vector<u8> &p) { if (p.size() == sizeof(M)) memcpy((void *)&m, p.data(), sizeof(M)); }
static size_t unz(void *to, size_t max, const u8 *in, size_t n, const Shared &h) { if (h.dict.empty()) return ZSTD_decompress(to, max, in, n); ZSTD_DCtx *x = ZSTD_createDCtx(); size_t g = ZSTD_decompress_usingDict(x, to, max, in, n, h.dict.data(), h.dict.size()); ZSTD_freeDCtx(x); return g; }
static bool unpack_mesh(const u8 *in, size_t n, u8 *R, size_t size, const Shared &sh, int kind) {
	if (n < 4) return false; u32 z = g32(in); if (size_t(z) + 4 > n) return false; auto m = std::make_unique<FileM>(); begin_(*m, sh.mesh[kind]); Coder<false> c; if (!c.start(in + 4 + z, in + n)) return false; std::vector<Desc> D; head(c, m->head, D); std::vector<Span> H = holes(D); u64 cut = 0; for (const Span &s : H) { if (u64(s.at) + s.size > size) return false; cut += s.size; } if (cut > size) return false;
	{ std::vector<u8> T(size - cut + 1); size_t g = unz(T.data(), size - cut, in + 4, z, sh); if (g != size - cut) return false; size_t t = 0, r = 0; for (const Span &s : H) { if (s.at < r) return false; memcpy(R + r, &T[t], s.at - r); t += s.at - r; r = size_t(s.at) + s.size; } memcpy(R + r, &T[t], size - r); }
	std::vector<Surf> S(D.size()); for (size_t i = 0; i < D.size(); i++) { const Desc &d = D[i]; Surf &s = S[i]; s.N = d.N; s.has = d.has; s.I.resize(d.idx.size()); for (size_t l = 0; l < d.idx.size(); l++) s.I[l].resize(d.idx[l].size / d.isz); if (d.of >= int(D.size()) || d.idx.empty()) return false; if (d.of < 0) { if ((d.has & PQ) && (size_t(d.box) + 24 > size || size_t(d.scale) + 16 > size)) return false; frame(s, d, R); surface(c, m->mesh, s, &sh.body); move<false>(s, d, R); } }
	for (size_t i = 0; i < D.size(); i++) if (D[i].of >= 0) { shadow(c, m->mesh, S[D[i].of], S[i]); move<false>(S[i], D[i], R); } return true;
}
// Every packed thing starts with what it is: 0 and 1 a resource with meshes, 2 a BC7 texture with its width, 3 and 4 an Ogg Vorbis file. False if it does not come out at exactly the size that was asked for.
static bool unpack(const u8 *in, size_t n, u8 *out, size_t size, const Shared &sh) {
	if (n < 2) return false; int what = in[0]; in++; n--; if (what < 2) return unpack_mesh(in, n, out, size, sh, what);
	if (what == 2) { if (n < 4) return false; auto m = std::make_unique<TexM>(); Coder<false> c; return c.start(in + 4, in + n) && size % 16 == 0 && texture(c, *m, out, size, int(g32(in))); }
	if (what < 5) { auto m = std::make_unique<OggM>(); begin_(*m, sh.ogg[what - 3]); Coder<false> c; std::vector<std::vector<u8>> P; std::vector<Page> G; u32 serial = 0; if (!c.start(in, in + n) || !ogg(c, *m, sh.heads, P, G, serial, 0)) return false; std::vector<u8> O = lay(P, G, serial); if (O.size() != size) return false; memcpy(out, O.data(), size); return true; }
	return false;
}
// common.bod: how much of each, then one zstd stream
static bool open_shared(const u8 *in, size_t n, Shared &h) {
	if (n < 24) return false; u32 a = g32(in), b = g32(in + 4), k = g32(in + 8), o = g32(in + 12), nh = g32(in + 16), tot = g32(in + 20); if (tot > 1u << 26 || nh > 64 || u64(a) + u64(b) * 24 + u64(k) * 2 + u64(o) * 2 > tot) return false; std::vector<u8> T(tot); if (ZSTD_decompress(T.data(), tot, in + 24, n - 24) != tot) return false; const u8 *p = T.data(), *e = p + tot; h.dict.assign(p, p + a); p += a;
	h.body.uv.resize(size_t(b) * 2); h.body.sk.assign(size_t(b) * 8, 0); for (u32 d = 0; d < 2; d++) { u32 last = 0; for (u32 i = 0; i < b; i++) { u32 x = 0; for (int j = 0; j < 4; j++) x |= u32(p[size_t(j) * b + i]) << (j * 8); last += x; h.body.uv[i * 2 + d] = last; } p += size_t(b) * 4; } for (u32 d = 0; d < 8; d++) for (u32 j = 0; j < 2; j++) { for (u32 i = 0; i < b; i++) h.body.sk[i * 8 + d] = u16(h.body.sk[i * 8 + d] | u32(p[i]) << (j * 8)); p += b; }
	h.body.index(); for (int i = 0; i < 2; i++) { h.mesh[i].assign(p, p + k); p += k; } for (int i = 0; i < 2; i++) { h.ogg[i].assign(p, p + o); p += o; } if ((k && k != sizeof(FileM)) || (o && o != sizeof(OggM))) return false;
	for (u32 i = 0; i < nh; i++) { for (int j = 0; j < 3; j++) { if (e - p < 4) return false; u32 l = g32(p); p += 4; if (l > size_t(e - p)) return false; h.heads.h[j].emplace_back(p, p + l); p += l; } h.heads.s.emplace_back(); if (!read_setup(h.heads.h[0].back(), h.heads.h[2].back(), h.heads.s.back(), false)) return false; } h.ok = true; return true;
}
}
