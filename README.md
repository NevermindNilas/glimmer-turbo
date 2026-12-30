# glimmer-turbo

[![Sponsor](https://img.shields.io/badge/Sponsor-ea4aaa?style=for-the-badge&logo=githubsponsors&logoColor=white)](https://github.com/sponsors/NevermindNilas)

Muse Glimmer 1.5 30B on one 24 GB NVIDIA card, 1.7 to 2.1 times as fast as stock llama.cpp, with less VRAM and without
changing what the model says.

It is a patch for a pinned version of [llama.cpp](https://github.com/ggml-org/llama.cpp), an installer and a benchmark
you can run yourself. You get the normal llama.cpp server: web UI and OpenAI-compatible API.

## Benchmarks

RTX 3090, Core i7-13700K, CachyOS Linux, 2026-12-19. The card has a mild tune (custom voltage curve, 365 W limit, memory at
10,126 instead of 9,751 MHz) that was the same in every run. A desktop and a browser were open during the public test. Two users with an RTX 3090 and
no desktop measured about the same total for glimmer-turbo (195 and 202 instead of 192). All columns use the same llama.cpp commit, the same
official INT4 model and drafter files, 262,144 tokens of context with a q8_0 cache, and the sampling Meta recommends
(temperature 1, top-p 0.95, top-k 64). Speeds are generated tokens per second, without prompt reading.

### Fixed public prompts (`bench/bench.py`)

| prompt | no drafter | stock | glimmer-turbo |
|---|---|---|---|
| write code | 46 | 103 | **176** |
| edit code | 46 | 133 | **253** |
| explain code | 45 | 132 | **230** |
| math | 47 | 165 | **301** |
| JSON | 47 | 132 | **221** |
| shell script | 47 | 104 | **158** |
| prose | 47 | 79 | **133** |
| advice | 47 | 81 | **131** |
| long context (about 90,000 characters of C++) | 41 | 156 | **272** |
| **all tokens / all time** | **46** | **113** | **192** |
| median answer | 47 | 128 | 214 |
| tokens per step | 1 | 3.37 | 4.32 |
| milliseconds per step | 21.8 | 29.8 | 22.5 |
| prompt reading (tokens per second) | 1433 | 1393 | 1710 |
| server VRAM (MiB) | 16,940 | 19,150 | 17,688 |

"Stock" uses the drafter with the best setting we found for it (probabilistic drafts of 7 tokens). 3 answers per prompt, up
to 700 tokens each, pooled over 3 runs of glimmer-turbo (200, 178 and 198 tokens per second: an active desktop takes GPU time)
and 2 of stock (113 and 113). The column without a drafter has 1 answer of up to 500 tokens, from an earlier session. Raw numbers are in `bench/results/`.

The VRAM of glimmer-turbo in both tables was measured again on 2026-12-21, after a 20,000 token prompt, because
`GLIMMER_MASK_FREE` lowered it (from 17,882 and 20,178). The speeds are from 2026-12-19. The faster prompt
reading of 2026-12-22 (see below) adds about 30 MiB.

### The same benchmark on someone else's card

Reported by a user in December 2026: another RTX 3090 in a home server without a desktop (Ryzen 9 7940HS), `bench/bench.py`
with 3 answers per prompt, and an uncensored INT4 version of the model instead of Meta's file. I did not run or check this myself.

| prompt | table above | their run |
|---|---|---|
| write code | 176 | 184 |
| edit code | 253 | 274 |
| explain code | 230 | 231 |
| math | 301 | 277 |
| JSON | 221 | 241 |
| shell script | 158 | 162 |
| prose | 133 | 122 |
| advice | 131 | 132 |
| long context | 272 | 340 |
| **all tokens / all time** | **192** | **195** |
| median answer | 214 | 226 |
| tokens per step | 4.32 | 4.11 |
| milliseconds per step | 22.5 | 21.1 |
| prompt reading (tokens per second) | 1710 | 1884 |

### Coding agent replay

24 real turns of one coding agent session, 7,000 to 37,000 tokens of context, 524,288 tokens of cache, top-k 20, with a
small LoRA adapter loaded. The session is private, so you cannot repeat this one.

| | stock (2 runs) | glimmer-turbo (4 runs) |
|---|---|---|
| median turn | 122 | 253 |
| all tokens / all time | 112 | 235 (single runs 228 to 244) |
| milliseconds per step | 30.8 | 22.1 |
| server VRAM (MiB) | 21,446 | 19,456 |

Stock here is the older, slower setting (greedy drafts of 7 tokens), so part of this gain is the better draft setting.

### Long contexts

Added 2026-12-22, measured on the same card. Before that, everything was tuned at 7,000 to 37,000 tokens.

| | before | now |
|---|---|---|
| writing at 118,000 to 146,000 tokens (tokens per second) | 137 | 150 |
| reading a 118,000 token prompt (tokens per second) | 1363 | 1444 |

Single runs on a private text, with a small LoRA adapter and the image projector loaded. The two writing runs gave different
answers, so the first line is uncertain: a simulation on recorded drafts gives less than +1 % at 65,000, +4 % at 131,000 and
+6 % at 200,000 tokens, and no change at 16,000.

**What to expect:** predictable text (code, edits, tool calls, math) gains most. Stories and open advice are slower on
every setup, because the drafter guesses fewer words correctly. Single runs vary by 5 to 10 %.

## Setup

You need:

- Linux with an NVIDIA card of 24 GB. Tested on the RTX 3090 only. RTX 30 and newer should build, but the kernels are tuned
  for the 3090. AMD and WSL are untested.
  For native Windows 11 there is an unofficial build by ApatheticMioz:
  [glimmer-turbo-win](https://github.com/ApatheticMioz/glimmer-turbo-win). I have not checked its scripts or binaries.
  For the TITAN RTX (Turing, RTX 20 generation) there is an unofficial, experimental Linux port by munggae-dev:
  [glimmer-turbo-sm75](https://github.com/munggae-dev/glimmer-turbo-sm75). I have not tested it.
- A recent NVIDIA driver and the CUDA toolkit (tested with CUDA 13.5), plus `git`, `cmake`, `curl` and a C++ compiler
  - Arch: `sudo pacman -S --needed cuda cmake git base-devel`
  - Ubuntu: install CUDA from [NVIDIA](https://developer.nvidia.com/cuda-downloads), then `sudo apt install build-essential cmake git curl`
- About 19 GB of disk space

```bash
git clone https://github.com/NevermindNilas/glimmer-turbo && cd glimmer-turbo
./install.sh     # fetches and patches llama.cpp, builds it (about 6 minutes on a 13700K), downloads 17.6 GB of model files
./run.sh         # starts the server
```

Open http://127.0.0.1:8080 for the chat page. For other programs, use:

- Base URL: `http://127.0.0.1:8080/v1`
- Model: `muse-glimmer-1.5-30b`
- API key: anything

Already have the two model files? `MODELS=/path/to/folder ./install.sh`, and the same for `run.sh`.

### Options

| setting | default | meaning |
|---|---|---|
| `CTX` | 262144 | context size. 524288 also fits in 24 GB (about 19.5 GB for the server). Lower it if VRAM is short |
| `PORT` | 8080 | |
| `TREE` | 1 | 0 uses a plain chain of drafts instead of a tree |
| `MODELS` | `./models` | folder of the model files |
| `GLIMMER_ATTN_W8` | 0 | 1 uses a different attention schedule (by ApatheticMioz), same output. It does nothing below about 7,000 tokens of context. Measured 1 to 4 % faster on two other RTX 3090s and 2 to 6 % slower on mine, so try both |
| `GLIMMER_MASK_FREE` | 1 | compares token positions on the GPU instead of storing a large attention mask (by ApatheticMioz), same output. Saves about 700 MB of VRAM at 524288 context, less at smaller sizes. 0 turns it off |
| `GLIMMER_SHARED_VISION` | 0 | 1 lets the image projector reuse the decoder compute buffers and reduces peak memory for [large images](#images-on-a-single-gpu) |
| `GLIMMER_CHAT_CACHE` | 1 | for several chats with a long shared system prompt: keeps them in the prompt cache so that switching between them reads less again. 0 uses llama.cpp's cache rules |
| `SPEC_TREE_TOTAL` | 32 | with several slots: how many guesses all draft trees of one step may have together. Above 32 the kernels read the weights twice |
| `GGML_CUDA_U4_PROMPT_BITS` | not set | `8,12,12` reads prompts about 15 % faster by rounding part of the calculation to 8 instead of 12 bits (by KarmaKomodo). `8` rounds all of it: about 30 % faster, but clearly less accurate. **Both change the output a little**, see [below](#does-it-change-the-output) |

To keep chats over a restart of the server, create a private folder once with `mkdir -p -m 700 ~/.cache/glimmer-prompts`, then use
`./run.sh --cache-disk ~/.cache/glimmer-prompts --cache-disk-max-size 6144`. Stop the server with Ctrl+C (once) and it saves them;
closing the terminal does not. The next start loads them instead of reading them again (42,000 tokens: about 1 instead of 24
seconds). This is an experimental llama.cpp option, off by default because the files hold the text of your chats (about 0.5 to 2 GB
each). They stay there until the size limit removes the oldest ones, so delete them yourself if you do not want them kept. It only
helps on the same day, because the system prompt holds the date.

Anything else goes to llama-server, for example `./run.sh --lora adapter.gguf --host 0.0.0.0`. There is no password by
default, so add `--api-key` before opening it to a network.

### Images on a single GPU

The image projector and decoder normally reserve separate compute buffers. With `GLIMMER_SHARED_VISION=1`,
the server waits for the target and draft before encoding an image, then reuses their buffers.
The KV cache stays separate. The image still counts against the request's context.

```bash
GLIMMER_SHARED_VISION=1 ./run.sh --mmproj mmproj-Muse-Glimmer-1.5-30B-INT4.gguf --image-max-tokens 4096
```

For 12,289 to 16,384 input patches, the vision feed-forward layers run in blocks of 4,096 patches.
The final block can overlap the previous one to keep the same matrix dimensions. Only new positions
are kept. This leaves the attention layers and the image grid intact. On one RTX 3090 the 4,096-token
vision workspace fell from 1,433.81 to 1,065.81 MiB before accounting for buffer sharing.
Reading a high-resolution image still takes longer than reading a smaller one.

Use the Muse Glimmer 1.5 image projector on the same GPU as the target. Leave the switch off for CPU projection,
tensor split or concurrent encoders. The server rejects incompatible schedulers when sharing is requested.
[Check the graph size change](bench/vision-memory.cpp) without running the server.

### Run the benchmark

```bash
./run.sh                                  # in one terminal
python3 bench/bench.py mycard             # in another, 3 to 5 minutes
python3 bench/bench.py --compare stock turbo mycard
```

### Problems

- **Out of memory at start:** close other programs that use the GPU (games, browsers), or use `CTX=65536 ./run.sh`.
- **nvcc not found:** `NVCC=/path/to/cuda/bin/nvcc ./install.sh`
- **Build fails:** the reason is in `build.log`. With less than 16 GB of RAM use `JOBS=2 ./install.sh`.
- **Download stopped:** run `./install.sh` again, it continues where it left off.

## How it works

- **Smaller, faster weights.** Every block of 256 weights in Meta's INT4 file uses a single scale and offset, but the format
  stores eight. The patch checks this while loading, keeps the same values in 133 instead of 144 bytes and multiplies them
  on the GPU's INT4 tensor cores. One pass over 16 tokens drops from 31 to 19 ms, and 1.1 GB of VRAM is freed.
  This works with every `-lm` load mode. Before 2026-12-24, `-lm none`, `mlock` and `dio` turned it off without a warning, so
  update (`git pull`, then `./install.sh`) if you use one of them.
- **A tree of guesses instead of a chain.** The drafter's scores give several likely continuations. The model checks 16
  to 32 of them in one pass (often only 8 at long contexts, where each one costs more) and keeps the longest correct path.
- **Less overhead.** Fused kernels for attention on the q8_0 cache, norms and the drafter, and top-k on the GPU.

## Does it change the output?

It is built not to, and this is what was tested:

- All 113.5 million weight blocks of the model and the drafter were read back from the GPU and match the file exactly.
- Over the whole model, the output is closer to a high-precision reference than stock: average KL divergence 0.00044 against
  0.00104 on one text and 0.00006 against 0.00038 on another. Single values inside a layer can still be less exact than
  stock in rare cases (about 0.5 % of synthetic worst-case columns). `GGML_CUDA_U4_BITS=16` is more exact and about 3 % slower.
- A drafted token is accepted or replaced by a rule that gives exactly the model's own distribution. Statistical tests on
  the real code (up to 200,000 trials per setting) found no difference from plain sampling.

The same seed does not give the same text as stock llama.cpp, because random numbers are used in a different order.

`GGML_CUDA_U4_PROMPT_BITS` is the exception, so it is off by default. Average KL divergence from a 16 bit reference, 10,240 tokens
of llama.cpp's documentation and of its C++ code (measured by KarmaKomodo; my own shorter test gave the same order, with
somewhat higher values for `8,12,12` and `8`):

| | documentation | code |
|---|---|---|
| not set | 0.00011 | 0.00025 |
| `8,12,12` (recommended) | 0.00040 | 0.00055 |
| stock llama.cpp, q8_0 cache | 0.00051 | 0.00064 |
| `8` | 0.00172 | 0.00216 |

The setting is used for every batch of more than 64 tokens. With one slot, only prompts are that large and writing keeps 12 bits. With
several slots, answers are also calculated this way while another slot reads a prompt, or when many slots write at the same time.
Parts of the model that a LoRA adapter changes always keep 12 bits, so they do not get faster. The server log says whether the
setting is on or was ignored because of a wrong value. Tested on the RTX 3090 only.

## Data in the patch

Two small tables were tuned on recorded coding agent sessions: how to grow the draft tree, and a shortcut for the drafter's
output layer (averages and six main directions of its hidden state). They contain no text, and they affect speed only.

## Limits

- One request at a time gets the full speed. Several requests share the 32 guesses of a step, and each needs a tree of at least 8, so
  `-np 4` is the most that keeps them within 32. Trees with several slots need a unified cache (`./run.sh -np 3 -kvu`, `CTX` is then
  shared by all slots); without `-kvu` the server falls back to plain drafts.
- The fast paths are written for Muse Glimmer 1.5 INT4 with its DFlash2 drafter and a q8_0 cache. Other models and settings
  run on normal llama.cpp code.
- Only tested with one GPU. `install.sh` builds for the first card that `nvidia-smi` lists.
- Images and video need Meta's `mmproj` file. The installer does not download it. To keep the projector on the CPU, use
  `./run.sh --mmproj mmproj-Muse-Glimmer-1.5-30B-INT4.gguf --no-mmproj-offload`. Only still images were tested with shared buffers.
- The longest context tested on the real server was about 146,000 tokens.
- 300 tokens per second is reached on some answers, not on average. Reading the weights once takes about 15 ms per step, so
  more needs a drafter that guesses better.

## License

MIT, like llama.cpp (`LICENSE`, `LICENSE.llama.cpp`). The model is not included: it is downloaded from
[Meta's page](https://huggingface.co/meta-models/Muse-Glimmer-1.5-30B-GGUF) under Apache 2.0 with Meta's usage policy.
This project is not affiliated with Meta or with llama.cpp.
