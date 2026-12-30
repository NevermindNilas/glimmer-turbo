// Check graph sizes without loading model weights or allocating GPU memory.
// Run after ./install.sh --build-only, from the repository root:
//   c++ -std=c++17 -Illama.cpp/{include,ggml/include,tools/mtmd} bench/vision-memory.cpp -Lllama.cpp/build/bin -Wl,-rpath-link,llama.cpp/build/bin -lmtmd -o /tmp/vision-memory
//   CUDA_VISIBLE_DEVICES="" LD_LIBRARY_PATH=llama.cpp/build/bin /tmp/vision-memory /path/to/mmproj.gguf

#include "mtmd.h"

#include <cstdio>
#include <cstdlib>

static size_t estimate(const char * projector, int limit, const char * flag) {
    if (setenv("GLIMMER_SHARED_VISION", flag, 1) != 0) {
        std::perror("setenv");
        std::exit(1);
    }
    auto params = mtmd_context_params_default();
    params.use_gpu = false;
    params.flash_attn_type = LLAMA_FLASH_ATTN_TYPE_ENABLED;
    params.n_threads = 1;
    params.warmup = true;
    params.image_max_tokens = limit;

    const auto usage = mtmd_get_memory_usage(projector, params);
    if (usage.image_max_tokens != limit || usage.backend_mem_usage.empty()) {
        std::fprintf(stderr, "Expected a Muse Glimmer 1.5 projector with a %d token limit\n", limit);
        std::exit(1);
    }
    size_t bytes = 0;
    for (const auto & entry : usage.backend_mem_usage) {
        bytes += entry.second;
    }
    return bytes;
}

int main(int argc, char ** argv) {
    if (argc != 2) {
        std::fprintf(stderr, "Usage: %s <Muse Glimmer 1.5 mmproj>\n", argv[0]);
        return 2;
    }

    for (const int limit : {1024, 3025, 3136, 4096}) {
        const size_t off = estimate(argv[1], limit, "0");
        const size_t on  = estimate(argv[1], limit, "1");
        std::printf("%d tokens, saved %.2f MiB\n", limit, (double(off) - double(on)) / (1024 * 1024));
        if (!off || !on || (limit < 3072 ? on != off : on >= off)) {
            return 1;
        }
    }
    return 0;
}
