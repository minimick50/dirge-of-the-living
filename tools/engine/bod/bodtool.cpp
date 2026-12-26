// Packs, and always unpacks again to compare: nothing is written that does not come back bit for bit. Usage:
//   bodtool mesh RAW DESC OUT COMMON     RAW is a resource with Godot's own compression undone, DESC says where its arrays are (see ../../meshes.py)
//   bodtool tex BLOCKS WIDTH OUT COMMON  BLOCKS are BC7 blocks, every size of the picture after the other
//   bodtool ogg FILE OUT COMMON
//   bodtool learn MODELS SOUNDS DICT OUT   finds what they all have in common (MODELS: raw and desc; SOUNDS: 0 or 1, and an .ogg). Built with -DBODTRAIN
#include "bodfile.h"
#include <cstdio>
#include <fstream>
#include <iterator>
#include <map>
#include <string>
#include <unordered_map>
using namespace bod;
#ifdef BODSTAT
namespace bod { double bodcost[64]; int bodtag = 0, bodcnt[8]; }
#endif
static std::vector<u8> read(const std::string &p) { std::ifstream f(p, std::ios::binary); return std::vector<u8>((std::istreambuf_iterator<char>(f)), {}); }
static std::vector<u8> squeeze(const std::vector<u8> &T, const std::vector<u8> &dict) { std::vector<u8> Z(ZSTD_compressBound(T.size())); ZSTD_CCtx *x = ZSTD_createCCtx(); size_t n = dict.empty() ? ZSTD_compressCCtx(x, Z.data(), Z.size(), T.data(), T.size(), 22) : ZSTD_compress_usingDict(x, Z.data(), Z.size(), T.data(), T.size(), dict.data(), dict.size(), 22); ZSTD_freeCCtx(x); Z.resize(n); return Z; }
static void guess(Desc &d, const Surf &s) { // is a texture coordinate a fixed number of times a place?
	if (!(d.has & U1)) return; for (int k = 0; k < 2; k++) for (int a = 0; a < 3; a++) { std::vector<std::pair<double, double>> X; for (u32 v = 0; v < s.N; v++) { V3 w = s.world(s.place(v)); double x = a == 0 ? w.x : (a == 1 ? w.y : w.z), u = d.has & PF ? f_of(s.uv[v * 2 + k]) : (s.scale[k] != 0 ? (s.uv[v * 2 + k] / 65535.0 - .5) * s.scale[k] : s.uv[v * 2 + k] / 65535.0); if (ab(x) >= .02) X.push_back({u / x, x}); }
		std::map<i32, int> h; for (auto &p : X) if (ab(p.first) > .001 && ab(p.first) < 200) h[i32(std::floor(p.first * 200 + .5))]++; int b = 0; i32 at = 0; for (auto &z : h) if (z.second > b) { b = z.second; at = z.first; } if (b * 25 < int(s.N) || b < 4) continue; std::vector<double> Q; for (auto &p : X) if (ab(p.second) >= .1 && ab(p.first * 200 - at) < 1.0) Q.push_back(p.first); if (Q.empty()) continue; std::sort(Q.begin(), Q.end()); double q = Q[Q.size() / 2]; i32 e = i32(std::floor(q * 100000 + .5)), r = i32(std::floor(q * 100 + .5)) * 1000; d.K[k][a] = std::abs(e - r) < 30 ? r : e; }
}
struct Job { std::vector<u8> R; std::vector<Desc> D; std::vector<Surf> S; std::vector<u8> rest; int kind = 0; };
static bool load(Job &j, const std::string &raw, const std::string &desc, const Common *B) {
	j.R = read(raw); std::ifstream f(desc); int ns = 0; f >> ns; if (!ns) return false; j.D.resize(ns); j.S.resize(ns); for (Desc &d : j.D) { int k; f >> d.has >> d.N >> d.isz >> d.of >> d.box >> d.scale >> d.vtx.at >> d.att.at >> d.skn.at >> k; d.vtx.size = d.N * vsize(d.has); d.att.size = d.N * asize(d.has); d.skn.size = d.has & SK ? d.N * 16 : 0; d.idx.resize(k); for (Span &s : d.idx) f >> s.at >> s.size; }
	for (int i = 0; i < ns; i++) { frame(j.S[i], j.D[i], j.R.data()); move<true>(j.S[i], j.D[i], j.R.data()); if (j.D[i].of < 0) { guess(j.D[i], j.S[i]); frame(j.S[i], j.D[i], j.R.data()); } }
	for (int i = 0; i < ns; i++) if (j.D[i].of >= 0) { Coder<true> t, u; auto k = std::make_unique<FileM>(), g = std::make_unique<FileM>(); Surf q = j.S[j.D[i].of]; surface(t, k->mesh, q, B); if (!shadow(u, g->mesh, q, j.S[i])) { printf("not a shadow: %d in %s\n", i, raw.c_str()); j.D[i].of = -1; } }
	size_t r = 0; for (const Span &s : holes(j.D)) { j.rest.insert(j.rest.end(), j.R.begin() + r, j.R.begin() + s.at); r = size_t(s.at) + s.size; } j.rest.insert(j.rest.end(), j.R.begin() + r, j.R.end()); j.kind = j.D[0].has & SK ? 1 : 0; return true;
}
static void pack(Coder<true> &c, FileM &m, Job &j, const Common *B) { head(c, m.head, j.D); for (size_t i = 0; i < j.D.size(); i++) if (j.D[i].of < 0) surface(c, m.mesh, j.S[i], B); for (size_t i = 0; i < j.D.size(); i++) if (j.D[i].of >= 0) shadow(c, m.mesh, j.S[j.D[i].of], j.S[i]); c.finish(); }
static bool pages(const std::vector<u8> &b, std::vector<std::vector<u8>> &P, std::vector<Page> &G, u32 &serial) { std::vector<u8> cur; size_t i = 0; while (i + 27 <= b.size()) { if (memcmp(&b[i], "OggS", 4)) return false; int ns = b[i + 26]; size_t j = i + 27 + ns; Page g; g.segs = u32(ns); for (int k = 7; k >= 0; k--) g.gran = i64(u64(g.gran) << 8 | b[i + 6 + k]); serial = g32(&b[i + 14]); G.push_back(g); for (int k = 0; k < ns; k++) { int s = b[i + 27 + k]; if (j + s > b.size()) return false; cur.insert(cur.end(), b.begin() + j, b.begin() + j + s); j += s; if (s < 255) { P.push_back(cur); cur.clear(); } } i = j; } return i == b.size() && P.size() >= 3; }
static bool ready(Heads &H, const std::vector<std::vector<u8>> &P, int &at, bool add) { for (at = 0; at < int(H.s.size()); at++) if (H.h[0][at] == P[0] && H.h[1][at] == P[1] && H.h[2][at] == P[2]) break; if (at == int(H.s.size())) { if (!add) return false; for (int i = 0; i < 3; i++) H.h[i].push_back(P[i]); H.s.emplace_back(); } if (H.s[at].books.empty() || H.s[at].books[0].tree.empty()) { H.s[at] = Setup(); return read_setup(H.h[0][at], H.h[2][at], H.s[at], true); } return true; }
#ifdef BODTRAIN
namespace bod { char *bodbase = nullptr; size_t bodsize = 0; typedef std::unordered_map<u32, std::array<u32, 17>> Seen; static Seen seen[4]; static int side = 0; void bodlearn(const void *m, int k, int v) { size_t o = size_t((char *)m - bodbase); if (bodbase && o < bodsize) { auto &q = seen[side][u32(o)]; q[16] = u32(k); q[v]++; } } }
template <class M> static void settle(Seen &S, std::vector<u8> &T) { std::vector<u8> R(sizeof(M), 0); M *m = new (R.data()) M(); char *p = (char *)m; int used = 0; { static M z; memcpy((void *)p, (void *)&z, sizeof(M)); } for (auto &q : S) { int K = int(q.second[16]); double tot = 0; for (int i = 0; i < K; i++) tot += q.second[i]; if (tot < 12) continue; used++; u8 n = u8(tot > 400 ? 16 : (tot > 60 ? 10 : 5)); auto put = [&](u16 *a, u16 *b) { double s = 0; for (int i = 0; i < K; i++) { u32 x = u32(s / (tot + .3 * K) * (32768 - 24 * K)) + 24 * i; a[i] = b[i] = u16(i ? (x + 4) & ~7u : 0); s += q.second[i] + .3; } };
		if (K == 2) { Bit *z = (Bit *)(p + q.first); u32 x = u32((q.second[0] + .4) / (tot + .8) * 65535); z->a = z->b = u16(std::min(65000u, std::max(500u, x)) & ~127u); z->n = n; } else if (K == 4) { Sym<4> *z = (Sym<4> *)(p + q.first); put(z->a, z->b); z->n = n; } else if (K == 8) { Sym<8> *z = (Sym<8> *)(p + q.first); put(z->a, z->b); z->n = n; } else { Sym<16> *z = (Sym<16> *)(p + q.first); put(z->a, z->b); z->n = n; } }
	T.insert(T.end(), (u8 *)p, (u8 *)p + sizeof(M)); printf("starting point: %d places learnt, of %zu bytes\n", used, sizeof(M)); }
static int learn(const char *list, const char *sounds, const char *dict, const char *out) {
	std::ifstream f(list), g(sounds); std::string a, b; std::vector<std::array<std::string, 2>> L, Q; while (f >> a >> b) L.push_back({a, b}); while (g >> a >> b) Q.push_back({a, b}); Shared h; h.dict = read(dict);
	{ std::map<std::array<u32, 2>, std::map<std::array<u16, 8>, int>> U; std::map<std::array<u32, 2>, int> F; for (auto &l : L) { Job j; if (!load(j, l[0], l[1], nullptr) || !j.kind) continue; std::map<std::array<u32, 2>, int> here; for (Surf &s : j.S) if ((s.has & SK) && (s.has & U1)) for (u32 v = 0; v < s.N; v++) { std::array<u32, 2> k = {s.uv[v * 2], s.uv[v * 2 + 1]}; std::array<u16, 8> w; memcpy(w.data(), &s.sk[v * 8], 16); U[k][w]++; here[k] = 1; } for (auto &k : here) F[k.first]++; }
		std::vector<std::array<u32, 2>> T; for (auto &k : F) if (k.second >= 4) T.push_back(k.first); // along a winding line, so that neighbours in the list are neighbours on the skin
		auto key = [](const std::array<u32, 2> &k) { u32 x = u32((f_of(k[0]) + 4) / 10 * 65535), y = u32((f_of(k[1]) + 4) / 10 * 65535); u64 z = 0; for (int i = 15; i >= 0; i--) z = z << 2 | ((y >> i & 1) << 1) | (x >> i & 1); return z; }; std::sort(T.begin(), T.end(), [&](const std::array<u32, 2> &p, const std::array<u32, 2> &q) { u64 x = key(p), y = key(q); return x != y ? x < y : p < q; });
		for (auto &k : T) { h.body.uv.push_back(k[0]); h.body.uv.push_back(k[1]); int best = 0; const std::array<u16, 8> *w = nullptr; for (auto &x : U[k]) if (x.second > best) { best = x.second; w = &x.first; } h.body.sk.insert(h.body.sk.end(), w->begin(), w->end()); } h.body.index(); printf("body: %zu corners\n", T.size()); }
	for (auto &l : L) { Job j; if (!load(j, l[0], l[1], &h.body)) continue; auto m = std::make_unique<FileM>(); bodbase = (char *)m.get(); bodsize = sizeof(FileM); side = j.kind; Coder<true> c; pack(c, *m, j, &h.body); bodbase = nullptr; }
	for (auto &l : Q) { std::vector<std::vector<u8>> P; std::vector<Page> G; u32 serial; int hd; if (!pages(read(l[1]), P, G, serial) || !ready(h.heads, P, hd, true)) { printf("FAILED %s\n", l[1].c_str()); return 1; } auto m = std::make_unique<OggM>(); bodbase = (char *)m.get(); bodsize = sizeof(OggM); side = 2 + (l[0] == "1"); Coder<true> c; if (!ogg(c, *m, h.heads, P, G, serial, hd)) { printf("FAILED %s\n", l[1].c_str()); return 1; } bodbase = nullptr; } printf("%zu ways to begin a sound\n", h.heads.s.size());
	std::vector<u8> T = h.dict; u32 n = u32(h.body.uv.size() / 2); for (int d = 0; d < 2; d++) { std::vector<u32> x(n); u32 last = 0; for (u32 i = 0; i < n; i++) { x[i] = h.body.uv[i * 2 + d] - last; last = h.body.uv[i * 2 + d]; } for (int j = 0; j < 4; j++) for (u32 i = 0; i < n; i++) T.push_back(u8(x[i] >> (j * 8))); } for (int d = 0; d < 8; d++) for (int j = 0; j < 2; j++) for (u32 i = 0; i < n; i++) T.push_back(u8(h.body.sk[i * 8 + d] >> (j * 8)));
	settle<FileM>(seen[0], T); settle<FileM>(seen[1], T); settle<OggM>(seen[2], T); settle<OggM>(seen[3], T); for (size_t i = 0; i < h.heads.s.size(); i++) for (int j = 0; j < 3; j++) { auto &x = h.heads.h[j][i]; for (int k = 0; k < 4; k++) T.push_back(u8(x.size() >> (k * 8))); T.insert(T.end(), x.begin(), x.end()); }
	std::vector<u8> Z = squeeze(T, {}), O(24); u32 hd[6] = {u32(h.dict.size()), n, u32(sizeof(FileM)), u32(sizeof(OggM)), u32(h.heads.s.size()), u32(T.size())}; for (int i = 0; i < 6; i++) p32(&O[i * 4], hd[i]); O.insert(O.end(), Z.begin(), Z.end()); auto q = std::make_unique<Shared>(); if (!open_shared(O.data(), O.size(), *q) || q->body.uv != h.body.uv || q->body.sk != h.body.sk || q->dict != h.dict || q->heads.h[2] != h.heads.h[2]) { printf("FAILED\n"); return 1; } std::ofstream o(out, std::ios::binary); o.write((char *)O.data(), O.size()); printf("%zu -> %zu\n", T.size(), O.size()); return 0;
}
#endif
static int done(const std::vector<u8> &O, const std::vector<u8> &R, const char *name, const char *out, const Shared &h) { std::vector<u8> B(R.size() + 1, 0xAA); if (!unpack(O.data(), O.size(), B.data(), R.size(), h) || memcmp(B.data(), R.data(), R.size())) { size_t i = 0; while (i < R.size() && B[i] == R[i]) i++; printf("FAILED %s at %zu of %zu\n", name, i, R.size()); return 1; } std::ofstream o(out, std::ios::binary); o.write((char *)O.data(), O.size()); printf("%s %zu -> %zu\n", name, R.size(), O.size()); return 0; }
int main(int n, char **a) {
	std::string w = n > 1 ? a[1] : "";
#ifdef BODTRAIN
	if (w == "learn" && n == 6) return learn(a[2], a[3], a[4], a[5]);
#endif
	if (!((w == "mesh" && n == 6) || (w == "tex" && n == 6) || (w == "ogg" && n == 5))) return 2; auto h = std::make_unique<Shared>(); std::vector<u8> q = read(a[n - 1]); if (!open_shared(q.data(), q.size(), *h)) { printf("FAILED common\n"); return 1; } int res = 1;
#ifdef BODSTAT
	for (double &x : bodcost) x = 0;
#endif
	if (w == "mesh") { Job j; if (!load(j, a[2], a[3], &h->body)) return 1;
#ifdef BODSTAT
		for (double &x : bodcost) x = 0;
#endif
		auto m = std::make_unique<FileM>(); begin_(*m, h->mesh[j.kind]); Coder<true> c; pack(c, *m, j, &h->body); std::vector<u8> Z = squeeze(j.rest, h->dict), O(5); O[0] = u8(j.kind); p32(&O[1], u32(Z.size())); O.insert(O.end(), Z.begin(), Z.end()); c.write(O); res = done(O, j.R, a[2], a[4], *h);
	} else if (w == "tex") { std::vector<u8> R = read(a[2]), T = R, O(5); O[0] = 2; p32(&O[1], u32(atoi(a[3]))); auto m = std::make_unique<TexM>(); Coder<true> c; if (!texture(c, *m, T.data(), T.size(), atoi(a[3]))) { printf("FAILED %s\n", a[2]); return 1; } c.finish(); c.write(O); res = done(O, R, a[2], a[4], *h);
	} else { std::vector<u8> R = read(a[2]), best; for (int k = 0; k < 2; k++) { std::vector<std::vector<u8>> P; std::vector<Page> G; u32 serial; int hd; if (!pages(R, P, G, serial) || !ready(h->heads, P, hd, false)) { printf("FAILED %s\n", a[2]); return 1; } auto m = std::make_unique<OggM>(); begin_(*m, h->ogg[k]); Coder<true> c; if (!ogg(c, *m, h->heads, P, G, serial, hd)) { printf("FAILED %s\n", a[2]); return 1; } c.finish(); std::vector<u8> O(1, u8(3 + k)); c.write(O); if (best.empty() || O.size() < best.size()) best = O; } res = done(best, R, a[2], a[3], *h); }
#ifdef BODSTAT
	const char *nm[] = {"head", "walk", "walk lods", "order", "shadow", "", "", "", "", "", "place", "facing", "coords", "tangent", "turn", "uv2", "colour", "skin", "", "", "w there", "w same", "w close", "w old", "w who", "w pick", "w seed", "w turn", "", "", "l there", "l same", "l close", "l old", "l who", "l pick", "l seed", "l turn"}; for (int i = 0; i < 38; i++) if (bodcost[i] > 1) printf("   %-14s %8.0f\n", nm[i], bodcost[i]);
#endif
	return res;
}
