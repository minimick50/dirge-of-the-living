// Bring Out the Dead's own packing, as compression mode 5. See tools/engine/bod in the game's repository.
// Mode 6 unpacks a resource ahead of time and keeps it: the next time that mode 5 is asked for the same one, it is there already. It returns nothing.
#pragma GCC optimize("O3") // a tenth faster, and the same answers
#include "core/io/file_access.h"
#include "core/os/condition_variable.h"
#include "core/os/mutex.h"
#include "core/templates/hash_map.h"
#include "core/templates/hash_set.h"
#include "bod/bodfile.h"

struct BodAhead {
	std::vector<uint8_t> data;
	bool done = false, good = false;
};
static BinaryMutex bod_mutex;
static ConditionVariable bod_ready;
static bod::Shared *bod_shared = nullptr;
static HashMap<uint64_t, BodAhead *> bod_ahead;
static HashSet<uint64_t> bod_used;

int64_t bod_unpack(uint8_t *p_dst, int64_t p_size, const uint8_t *p_src, int64_t p_src_size, bool p_ahead) {
	ERR_FAIL_COND_V(p_size < 0 || p_src_size < 1, -1);
	uint64_t key = uint64_t(p_size) * 0x9E3779B97F4A7C15ull;
	BodAhead *here = nullptr;
	if (p_src[0] < 2) {
		for (int64_t i = 0; i < p_src_size; i += 8) {
			uint64_t x = 0;
			memcpy(&x, p_src + i, size_t(MIN(p_src_size - i, int64_t(8))));
			key = (key ^ x) * 0xFF51AFD7ED558CCDull;
			key ^= key >> 32;
		}
	}
	{
		MutexLock<BinaryMutex> lock(bod_mutex);
		if (!bod_shared) {
			bod_shared = new bod::Shared();
			Vector<uint8_t> f = FileAccess::get_file_as_bytes("res://data/common.bod");
			if (f.is_empty() || !bod::open_shared(f.ptr(), f.size(), *bod_shared)) {
				bod_shared->ok = false;
			}
		}
		if (p_ahead) {
			if (p_src[0] > 1 || bod_ahead.has(key) || bod_used.has(key)) {
				return 0;
			}
			here = new BodAhead();
			bod_ahead[key] = here;
		} else if (p_src[0] < 2) {
			bod_used.insert(key);
			while (bod_ahead.has(key) && !bod_ahead[key]->done) {
				bod_ready.wait(lock);
			}
			if (bod_ahead.has(key)) {
				here = bod_ahead[key];
				bod_ahead.erase(key);
			}
		}
	}
	if (!p_ahead && here) {
		const bool same = here->good && here->data.size() == size_t(p_size);
		if (same) {
			memcpy(p_dst, here->data.data(), size_t(p_size));
		}
		delete here;
		here = nullptr;
		if (same) {
			return p_size;
		}
	}
	bool good = bod_shared->ok;
	if (here) {
		std::vector<uint8_t> data(good ? size_t(p_size) : 0);
		good = good && bod::unpack(p_src, size_t(p_src_size), data.data(), data.size(), *bod_shared);
		MutexLock<BinaryMutex> lock(bod_mutex);
		here->data.swap(data);
		here->good = good;
		here->done = true;
		bod_ready.notify_all();
		return 0;
	}
	ERR_FAIL_COND_V_MSG(!good, -1, "data/common.bod is missing, or is not from this version of the game.");
	ERR_FAIL_COND_V_MSG(!bod::unpack(p_src, size_t(p_src_size), p_dst, size_t(p_size), *bod_shared), -1, "This was not packed by this version of the game, or it is damaged.");
	return p_size;
}
