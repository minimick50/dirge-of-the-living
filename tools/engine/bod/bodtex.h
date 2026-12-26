// Lossless packing of BC7 textures: every block is taken apart into its choices, each is stored by what the blocks and pixels beside it chose, and unpacking
// writes the very same sixteen bytes again. Nothing is encoded anew.
#pragma once
#include "bodpack.h"
#include "bodparts.h"
namespace bod {
struct Mode7 { u8 ns, pb, rb, isb, cb, ab, ep, sp, i1, i2; };
static const Mode7 M7[8] = {{3, 4, 0, 0, 4, 0, 1, 0, 3, 0}, {2, 6, 0, 0, 6, 0, 0, 1, 3, 0}, {3, 6, 0, 0, 5, 0, 0, 0, 2, 0}, {2, 6, 0, 0, 7, 0, 1, 0, 2, 0}, {1, 0, 2, 1, 5, 6, 0, 0, 2, 3}, {1, 0, 2, 0, 7, 8, 0, 0, 2, 2}, {1, 0, 0, 0, 7, 7, 1, 0, 4, 0}, {2, 6, 0, 0, 5, 5, 1, 0, 2, 0}};
struct Blk { u8 mode = 0, part = 0, rot = 0, sel = 0, e[4][6] = {{0}}, p[6] = {0}, i1[16] = {0}, i2[16] = {0}; }; // e: channel, then end (two to a part)
template <bool RD> static bool cut7(u8 *q, Blk &b) { // between a block's bits and its choices
	u64 w[2] = {0, 0}; int at = 0; if (RD) memcpy(w, q, 16); auto f = [&](u8 &v, int n) { if (!n) return; int k = at >> 6, s = at & 63; if (RD) { u64 x = w[k] >> s; if (s + n > 64) x |= w[1] << (64 - s); v = u8(x & ((1u << n) - 1)); } else { w[k] |= u64(v) << s; if (s + n > 64) w[1] |= u64(v) >> (64 - s); } at += n; };
	if (RD) { if (!q[0]) return false; b.mode = u8(__builtin_ctz(q[0])); at = b.mode + 1; } else { u8 one = u8(1u << b.mode); f(one, b.mode + 1); } const Mode7 &m = M7[b.mode]; f(b.part, m.pb); f(b.rot, m.rb); f(b.sel, m.isb); int ne = m.ns * 2; for (int c = 0; c < 3; c++) for (int i = 0; i < ne; i++) f(b.e[c][i], m.cb); for (int i = 0; m.ab && i < ne; i++) f(b.e[3][i], m.ab); for (int i = 0; m.ep && i < ne; i++) f(b.p[i], 1); for (int i = 0; m.sp && i < m.ns; i++) f(b.p[i], 1);
	const u8 *P = m.ns > 1 ? PARTS[m.ns - 2][b.part] : nullptr; for (int i = 0; i < 16; i++) f(b.i1[i], m.i1 - (P ? P[i] >> 2 & 1 : !i)); for (int i = 0; m.i2 && i < 16; i++) f(b.i2[i], m.i2 - !i); if (!RD) memcpy(q, w, 16); return true;
}
struct TexM { Sym<8> mode[9][9]; Sym<4> rot[5], ph[8][2]; Sym<16> pl[8][4]; Bit sel[2], p[8][2][3]; Num e0[8][4][8], e1[8][4][8]; Sym<16> i4[18][18]; Sym<8> i3[8][10][10]; Sym<4> i2[8][6][6]; };
struct Tone { u8 lo[4], hi[4], mode; }; // the first part's two ends, as whole bytes
template <bool E> static bool texture(Coder<E> &c, TexM &m, u8 *D, size_t n, int width) {
	size_t off = 0; for (int w = width; off < n; w = w > 1 ? w / 2 : 1) { int bw = (w + 3) / 4; std::vector<Tone> up(bw); for (Tone &t : up) { memset(&t, 128, sizeof t); t.mode = 8; } std::vector<Blk> above(bw); for (int y = 0; y < bw; y++) { Tone left; memset(&left, 128, sizeof left); left.mode = 8; Blk lb; for (int x = 0; x < bw; x++, off += 16) { if (off + 16 > n) return false; Blk b; if (E && !cut7<true>(D + off, b)) return false; Tone &u = up[x], t; memset(&t, 255, sizeof t);
		b.mode = u8(c.pick(m.mode[left.mode][u.mode], b.mode)); const Mode7 &q = M7[b.mode]; if (q.pb) { int h = c.pick(m.ph[b.mode][0], b.part >> 4), l = c.pick(m.pl[b.mode][h], b.part & 15); b.part = u8(h << 4 | l); } if (q.rb) b.rot = u8(c.pick(m.rot[left.mode == b.mode ? lb.rot : 4], b.rot)); if (q.isb) b.sel = u8(c.bit(m.sel[left.mode == b.mode ? lb.sel : 0], b.sel));
		int ne = q.ns * 2; int dv[6] = {0}; for (int ch = 0; ch < (q.ab ? 4 : 3); ch++) { int bits = ch < 3 ? q.cb : q.ab, mx = (1 << bits) - 1; auto k8 = [&](int v) { return bits == 8 ? v : (v << (8 - bits)) | (v >> (2 * bits - 8)); }; int a, z; { int la = left.lo[ch], lz = left.hi[ch], ua = u.lo[ch], uz = u.hi[ch]; if (left.mode == 8 && u.mode != 8) { la = ua; lz = uz; } else if (u.mode == 8) { ua = la; uz = lz; } a = (la + ua + lz + uz) * mx; z = (ab(la - lz) + ab(ua - uz)) * mx; a = (a + 510) / 1020; z = (z + 255) / 510; }
			for (int i = 0; i < ne; i += 2) { int pa = i ? (b.e[ch][i - 2] + b.e[ch][i - 1] + 1) / 2 : a, d1 = dv[i] < -1 ? 0 : (dv[i] > 1 ? 2 : 1), cx = ch ? d1 : 3 + std::min(4, len_(u32(z))); int v = pa + snum(c, m.e0[b.mode][ch][cx], int(b.e[ch][i]) - pa); b.e[ch][i] = u8(v); int dx = v - pa, pz = pa - dx; pz = pz < 0 ? 0 : (pz > mx ? mx : pz); int d2 = dv[i + 1] < -1 ? 0 : (dv[i + 1] > 1 ? 2 : 1); int w2 = pz + snum(c, m.e1[b.mode][ch][ch ? d2 : 3 + std::min(4, len_(u32(dx < 0 ? -dx : dx)))], int(b.e[ch][i + 1]) - pz); b.e[ch][i + 1] = u8(w2); if (!ch) { dv[i] = dx; dv[i + 1] = w2 - pz; } }
			t.lo[ch] = u8(k8(b.e[ch][0])); t.hi[ch] = u8(k8(b.e[ch][1])); }
		int np = q.ep ? ne : (q.sp ? q.ns : 0); for (int i = 0; i < np; i++) b.p[i] = u8(c.bit(m.p[b.mode][i & 1][i ? b.p[i - 1] : 2], b.p[i])); const u8 *P = q.ns > 1 ? PARTS[q.ns - 2][b.part] : nullptr;
		for (int s = 0; s < (q.i2 ? 2 : 1); s++) { u8 *I = s ? b.i2 : b.i1; int k = s ? q.i2 : q.i1, no = 1 << k; const u8 *L = lb.mode == b.mode && left.mode != 8 && !P ? (s ? lb.i2 : lb.i1) : nullptr, *A = above[x].mode == b.mode && u.mode != 8 && !P ? (s ? above[x].i2 : above[x].i1) : nullptr; (void)L; (void)A;
			for (int i = 0; i < 16; i++) { int l = no, a = no; if (i & 3) { if (!P || (P[i] & 3) == (P[i - 1] & 3)) l = I[i - 1]; } if (i > 3) { if (!P || (P[i] & 3) == (P[i - 4] & 3)) a = I[i - 4]; } I[i] = u8(k == 4 ? c.pick(m.i4[l][a], I[i]) : (k == 3 ? c.pick(m.i3[b.mode][l][a], I[i]) : c.pick(m.i2[(b.mode + s * 4) & 7][l][a], I[i]))); } }
		t.mode = b.mode; left = t; u = t; if (!E) cut7<false>(D + off, b); lb = b; above[x] = b; } } }
	return off == n;
}
}
