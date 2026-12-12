# Cost and Speed Optimization for LLM-Based Multi-Agent Workflows in VLSI/EDA

Notes compiled 09/12/2026. Pricing figures are dated per source. "Vendor claim" = not independently measured. "Peer-reviewed" = published at a named venue; "preprint" = arXiv only.

Provenance note for Anthropic figures: taken from the Claude API reference bundled with Claude Code (model/price table marked "cached: 2026-11-03"), not from a live fetch of the pricing page. The canonical pages are linked; re-check before quoting in a budget.

## 1. Prompt caching across providers and prompt-structure practices

### Takeaway
By late 2026 all four providers bill cached-prefix reads at roughly 0.025x-0.1x of base input, with Anthropic and newer OpenAI models charging a 1.25x write premium and Gemini charging none; measured savings in agent loops are 41-80% of API cost. The dominant engineering rule is identical everywhere: caching is an exact prefix match, so freeze tools + system prompt, keep history append-only, and never switch model/tools/effort mid-session.

### Cited Findings

Anthropic (Claude API; figures cached 03/11/2026)
- Cache reads cost ~0.1x base input; 0.05x on Opus 5.5 ($0.20/MTok) and Sonnet 5.5 ($0.10/MTok); 0.025x on Fable 5.2 ($0.20/MTok). Writes cost 1.25x (5-minute TTL) or 2x (1-hour TTL). Break-even: 2 requests at 5-min TTL, 3 at 1-hour TTL — [Anthropic prompt caching docs](https://platform.claude.com/docs/en/build-with-claude/prompt-caching)
- Minimum cacheable prefix is model-dependent and not monotonic: 512 tokens on Opus 5.5/5, Sonnet 5.5, Haiku 5.5, Fable 5.x; 1,024 on Opus 4.8, Sonnet 5, Sonnet 4.6; 2,048 on Opus 4.7; 4,096 on Opus 4.6/4.5 and Haiku 4.5. Shorter prefixes silently do not cache — [Anthropic prompt caching docs](https://platform.claude.com/docs/en/build-with-claude/prompt-caching)
- Max 4 breakpoints per request; render order is tools -> system -> messages; a read refreshes the TTL at no cost; TTL is measured from the start of the request, so a 4-minute generation leaves ~1 minute on a 5-minute entry — [Anthropic prompt caching docs](https://platform.claude.com/docs/en/build-with-claude/prompt-caching)
- Caches are model-scoped and isolated per workspace (per organization on Bedrock and Vertex). A sub-agent or compaction fork only hits the parent's cache if it reuses the parent's exact system, tools and model, then appends its own content — [Anthropic prompt caching docs](https://platform.claude.com/docs/en/build-with-claude/prompt-caching)
- Base prices per MTok in/out: Fable 5.2 $8/$40; Opus 5.5 $4/$20; Sonnet 5.5 $2/$10; Haiku 5.5 $0.10/$0.50 (prompts up to 100K tokens; $0.50/$2.50 beyond) — [Anthropic pricing](https://platform.claude.com/docs/en/about-claude/pricing)
- Cache reads do not count toward input-token rate limits on most models, so a warm cache also raises effective throughput — [Anthropic prompt caching docs](https://platform.claude.com/docs/en/build-with-claude/prompt-caching)

OpenAI (docs fetched 09/12/2026)
- Caching is on by default; cached input is "discounted up to 95%". Minimum cacheable prompt is 1,024 tokens for GPT-5.6 and later — [OpenAI prompt caching guide](https://developers.openai.com/api/docs/guides/prompt-caching)
- For GPT-5.6 and later, cache writes cost 1.25x standard input for the default 30-minute lifetime; a 12-hour minimum lifetime is available in the Responses API at 2.5x. Reads cost 0.1x on most of these models and 0.05x on GPT-6.2 Astra/Sol and GPT-6.1 Sol/Terra. One write plus nine reads costs 2.15x versus 10x uncached — [OpenAI prompt caching guide](https://developers.openai.com/api/docs/guides/prompt-caching)
- GPT-5.6+ supports explicit breakpoints (up to four cache writes per request) so volatile tail content is not written; earlier models are implicit-only — [OpenAI prompt caching guide](https://developers.openai.com/api/docs/guides/prompt-caching)
- Settings that change the cached prefix: model, tools (names, schemas, ordering), parallel_tool_calls, structured-output format, reasoning.effort, verbosity, and compaction — [OpenAI prompt caching guide](https://developers.openai.com/api/docs/guides/prompt-caching)

Google Gemini (docs fetched 09/12/2026)
- Implicit caching is default on Gemini 2.5 and newer, with no storage fee and no write surcharge. Cached input costs 95% less on Gemini 4 models and up to 90% less on Gemini 3.x/2.5. Minimum is 4,096 input tokens on the listed models — [Gemini context caching docs](https://ai.google.dev/gemini-api/docs/caching)
- Implicit caching is opportunistic with no guaranteed retention: best-effort TTL up to 24 hours in RAM; Gemini 4 may hold evicted prefixes on encrypted SSD for up to 12 hours (not for zero-data-retention projects). Keep-alive requests do not guarantee a hit — [Gemini context caching docs](https://ai.google.dev/gemini-api/docs/caching)
- Gemini 4 and the Interactions API support implicit caching only; explicit caches exist only on Gemini 3/2.5 via GenerateContent — [Gemini context caching docs](https://ai.google.dev/gemini-api/docs/caching)
- Gemini 4 serializes thinking_level first, then tools, then system_instruction, then history. Changing thinking_level mid-session invalidates 100% of the prefix; adding or reordering non-deferred tools invalidates system prompt and history — [Gemini context caching docs](https://ai.google.dev/gemini-api/docs/caching)

AWS Bedrock (docs fetched 09/12/2026)
- Bedrock offers implicit (best-effort) and explicit caching. Explicit minimums range 512-4,096 tokens per checkpoint; current Claude models allow 4 checkpoints with 5-minute and 1-hour TTLs — [Bedrock prompt caching](https://docs.aws.amazon.com/bedrock/latest/userguide/prompt-caching.html)
- A cache entry lives on the server that processed the request; cross-region inference "may lead to increased cache writes" at high demand. Prompt caching is not supported with the batch inference API — [Bedrock prompt caching](https://docs.aws.amazon.com/bedrock/latest/userguide/prompt-caching.html)

Measured savings and practices
- Preprint, 500+ agent sessions on DeepResearch Bench with a 10K-token system prompt: caching cut API cost 41-80% and TTFT 13-31%. Best mode per model: GPT-5.2 79.6% cost / 13.0% TTFT; Claude Sonnet 4.5 78.5% / 22.9%; Gemini 2.5 Pro 41.4% / 6.1%; GPT-4o 45.9% / 30.9% — [Lumer et al., "Don't Break the Cache", arXiv 2601.06007](https://arxiv.org/html/2601.06007v2)
- Same study: strategies differ by only 2-4 points on cost because the stable system prompt drives the savings; naive full-context caching can regress latency (GPT-4o TTFT -8.8%). At a 50K-token prompt, savings reach 89% (GPT-5.2) and 88% (Sonnet 4.5) — [arXiv 2601.06007](https://arxiv.org/html/2601.06007v2)
- Same study: dynamic tool sets (e.g. MCP discovery) invalidate the prefix; keep a fixed set of general tools and do dynamic work through code generation. Summarizing or pruning old tool calls breaks cached history — [arXiv 2601.06007](https://arxiv.org/html/2601.06007v2)
- Manus (practitioner blog, 18/07/2025): KV-cache hit rate is "the single most important metric" for a production agent; average input:output ratio is ~100:1. Rules: stable prefix (no second-precision timestamps), append-only context, deterministic JSON serialization, explicit breakpoints, session-sticky routing on self-hosted vLLM — [Manus context engineering blog](https://manus.im/blog/Context-Engineering-for-AI-Agents-Lessons-from-Building-Manus)
- Peer-reviewed (ACM, 10/2026), coding agents: 98.1-99.0% of input tokens were served from the prefix cache, so flat list pricing overstates real cost by 6.5-7.8x; the authors call this near-ideal caching, not a deployment constant — [TurnCost, doi 10.1145/3843779.3844635](https://doi.org/10.1145/3843779.3844635)
- Preprint (07/2026): agent loops that wait minutes on a tool let the cached prefix expire and pay full prefill again; a warm 100K prefix returned ~0.8 s faster TTFT on Anthropic and ~4 s on DeepSeek at a 600 s gap — [Khailo, "Keeping the Cache Warm Pays", arXiv 2607.19214](https://arxiv.org/html/2607.19214v1)
- Preprint (10/2026): study of 120 caching-related pull requests in 10 open-source agent systems found most cache mis-integrations fail silently — [Zhang et al., arXiv 2610.34817](https://doi.org/10.48550/arxiv.2610.34817)
- Anthropic guidance for idle gaps of 5-60 minutes: use the 1-hour TTL, or on the 0.025x-read models keep the 5-minute entry alive by re-sending the request with max_tokens 0 shortly before expiry — [Anthropic prompt caching docs](https://platform.claude.com/docs/en/build-with-claude/prompt-caching)

### Inferences
- EDA tool calls are the worst case for cache TTLs: a synthesis or P&R run of 8-45+ minutes outlasts a 5-minute Anthropic entry, and often a 30-minute OpenAI entry. A VLSI agent should either use the long TTL (1 hour / 12 hours), send keep-alives while the tool runs, or end the turn and resume from a compact state file instead of a long cached transcript.
- For a multi-agent VLSI system, one shared byte-identical block (tool definitions, PDK/flow conventions, coding rules) at the head of every agent's prompt, with the role-specific part after a breakpoint, lets all sub-agents on the same model read one cache entry.
- Mixing models per role (cheap worker, strong orchestrator) splits the cache by model; the shared-prefix benefit only applies within each model.
- Gemini's zero write premium suits fan-out of many short one-shot calls over a shared prefix; Anthropic and OpenAI explicit breakpoints give more predictable hits for long tool loops.

### Gaps
- Exact per-model dollar prices for OpenAI and Gemini were not retrieved (only discount ratios). Bedrock per-model cache read/write prices were not retrieved.
- No published measurement of cache hit rates or savings in an EDA/VLSI agent workload was found.
- Whether OpenAI pre-GPT-5.6 models charge any write premium was not confirmed on the fetched page.

## 2. Batching: batch APIs and server-side continuous batching

### Takeaway
Asynchronous batch APIs give a flat 50% discount for work nobody is waiting on, and on Anthropic the discount stacks with caching. For self-hosted models, continuous batching is standard in every serving engine and is the main reason throughput-per-GPU, and therefore cost per token, depends on utilization.

### Cited Findings
- OpenAI Batch API: 50% lower cost than synchronous, separate higher rate limits, 24-hour completion window ("often more quickly"), one model per input file, 200 MB upload limit — [OpenAI Batch guide](https://developers.openai.com/api/docs/guides/batch)
- Anthropic Message Batches: 50% off every token in the request including cache reads and writes; results return in any order and must be keyed by custom_id — [Anthropic batch processing docs](https://platform.claude.com/docs/en/build-with-claude/batch-processing)
- Anthropic fast mode is not available with the Batch API — [Anthropic fast mode docs](https://platform.claude.com/docs/en/build-with-claude/fast-mode)
- Gemini has Batch and Flex tiers; on Gemini 4 and 3.6/3.8 Flash the full cache discount applies on Batch, while Gemini 3.1 Pro Preview bills cache hits on Batch/Flex at the Standard cached rate — [Gemini context caching docs](https://ai.google.dev/gemini-api/docs/caching)
- Bedrock: prompt caching is not supported with batch inference — [Bedrock prompt caching](https://docs.aws.amazon.com/bedrock/latest/userguide/prompt-caching.html)
- Continuous batching re-forms the batch after every generated token; it is standard in vLLM and SGLang, called in-flight batching in TensorRT-LLM, and on by default in the llama.cpp server — [Wenjie Yin, self-hosting LLM inference (blog)](https://wenjieyin.com/blog/self-hosting-llm-inference)
- Peer-reviewed (ACL 2025), vLLM: 4-bit weight quantization (W4A16) is the most cost-efficient for synchronous serving, while 8-bit (W8A8) wins under asynchronous continuous batching — [Kurtic et al., ACL 2025](https://aclanthology.org/2025.acl-long.1304.pdf)

### Inferences
- VLSI workloads that fit batch (no human waiting, results needed by morning): nightly regression-failure triage, lint/CDC/synthesis-log summarization, per-module documentation and assertion drafting, scoring candidate RTL variants, and generating parameter sets for a design-space sweep whose EDA runs take hours anyway.
- Batch does not fit a closed tool loop: each agent turn would wait up to the batch window. Use it for the "wide" single-shot stages before or after the loop.
- On-prem, queueing the same offline jobs overnight raises GPU utilization, which is the main driver of self-hosted cost per token (see section 4).

### Gaps
- Gemini and Bedrock batch discount percentages were not verified on a primary page in this session.
- OpenAI Flex-tier pricing and latency were not retrieved.
- No published study of batch-API use in EDA flows was found.

## 3. Model routing, cascades and effort controls

### Takeaway
Routing can cut cost 2-3.7x at ~95% of strong-model quality on chat-style benchmarks, but 2025-2026 re-evaluations show many routers do not beat simply using the best single model, and switching models mid-task forfeits the prompt cache. Lowering reasoning effort on one strong model is now a competitive first lever.

### Cited Findings
- RouteLLM (preprint, later versions 2025): routers "reduce costs by over 2 times without sacrificing response quality"; best router saves 3.66x on MT Bench at 95% of GPT-4 quality, but only 1.41x on MMLU (92% quality) and 1.49x on GSM8K (87% quality) — [Ong et al., arXiv 2406.18665](https://arxiv.org/html/2406.18665v4)
- LLMRouterBench (Findings of ACL 2026; 400K instances, 21 datasets, 33 models): top routers reach up to 4% accuracy gain over the best single model and up to 31.7% cost reduction at matched accuracy; several routers, including a commercial one, fail to beat the best single model, and binary routers such as FrugalGPT and HybridLLM struggle to save cost while preserving accuracy — [LLMRouterBench](https://aclanthology.org/2026.findings-acl.1881.pdf)
- "Routing collapse" (preprint 02/2026): as budget rises, routers default to the most expensive model even when cheaper ones suffice; EquiRouter reaches GPT-4-level quality at 77% of cost versus over 93% for the best prior routers on RouterBench — [Lai and Ye, arXiv 2602.03478](https://arxiv.org/abs/2602.03478)
- Cascade routing (ICML 2025) unifies routing and cascading; the quality estimator is the critical factor for whether either helps — [Dekoninck et al., PMLR v267](https://proceedings.mlr.press/v267/dekoninck25a)
- MTRouter (ACL 2026), turn-level routing in multi-turn tasks: beats GPT-5 on ScienceWorld at 58.7% lower cost and is competitive on HLE at 43.4% lower cost; the authors note switching models loses the KV/prompt cache and forces re-processing of the whole trajectory — [MTRouter](https://doi.org/10.18653/v1/2026.acl-long.2045)
- RouterArena (preprint 11/2025) provides an open leaderboard for routers — [RouterArena, arXiv 2510.00202](https://arxiv.org/html/2510.00202v3)
- Anthropic's lead-agent/sub-agent pattern: Opus 4 lead with Sonnet 4 sub-agents beat single-agent Opus 4 by 90.2% on an internal research eval (vendor-reported) — [Anthropic multi-agent research system](https://www.anthropic.com/research/multi-agent-research-system)
- Anthropic guidance (11/2026): effort is the first quality-trading lever after caching and batch; before building a multi-model cascade, test the most capable model at lower effort, because caches are model-scoped and a cascade forfeits cache reuse; judge cost per completed task, not per request — [Anthropic effort docs](https://platform.claude.com/docs/en/build-with-claude/effort)
- Effort levels on current Claude models are low/medium/high/xhigh/max; fixed thinking token budgets are removed on current models; default is medium on Opus 5.5 and Haiku 5.5, high elsewhere; a top-level effort change invalidates the message cache unless sent as a per-message setting (beta) — [Anthropic effort docs](https://platform.claude.com/docs/en/build-with-claude/effort)
- On Gemini 4, thinking_level sits first in the prefix, so changing it busts the entire cache; on OpenAI, reasoning.effort is part of the cached prefix — [Gemini caching docs](https://ai.google.dev/gemini-api/docs/caching); [OpenAI prompt caching guide](https://developers.openai.com/api/docs/guides/prompt-caching)
- EDA example of static role-based routing: StateTune used a non-reasoning model for 81% of tokens and a reasoning model for 19% (peer-reviewed, 08/2026) — [StateTune](https://doi.org/10.1145/3831252.3834031)

### Inferences
- For VLSI agents, static routing by role (log parsing, report extraction, lint triage on a small model; architecture decisions, timing-closure strategy, debug on a strong model) is safer than a learned per-query router: no router training data exists for EDA and role routing keeps each agent's cache intact.
- Cascades fit EDA where a cheap verifier exists: accept a small model's RTL if it compiles and passes the testbench or formal check, escalate otherwise. The verifier is a tool run, not a learned quality estimator, which sidesteps the weak-estimator problem.
- Benchmark savings (2-3.7x) come from chat-style data; expect less on hard RTL/verification tasks where the small model fails more often.

### Gaps
- FrugalGPT's original headline figure (up to 98% cost reduction) was not re-verified from the primary paper in this session.
- No routing or cascade study on Verilog/EDA tasks was found.
- No independent measurement of effort level versus quality on RTL tasks was found.

## 4. Quantization, self-hosting and domain models for Verilog/EDA

### Takeaway
8-bit quantization is effectively lossless and well-done 4-bit costs a few points on code benchmarks for large models, but small models degrade more. Open RTL-specialized 7-32B models now match 2024-era frontier models on VerilogEval, yet trail 2026 frontier models by roughly 15-20 points and remain weak on the harder CVDP benchmark.

### Cited Findings

Quantization quality
- Peer-reviewed (ACL 2025; 500K+ evaluations on Llama-3.1 8B/70B/405B): FP8 is effectively lossless; well-tuned INT8 loses 1-3%; INT4 weight-only is competitive with 8-bit — [Kurtic et al., ACL 2025](https://aclanthology.org/2025.acl-long.1304.pdf)
- Same paper, code benchmarks: Llama-3.1-8B HumanEval 67.3 -> 67.1 (GPTQ 4-bit) / 63.0 (AWQ 4-bit), MBPP 68.1 -> 65.8 / 62.8; Llama-3.1-70B HumanEval 79.7 -> 80.5 / 79.4, MBPP 82.5 -> 81.9 / 80.8. GPTQ beat AWQ on real-world tasks in this setup — [Kurtic et al., ACL 2025](https://aclanthology.org/2025.acl-long.1304.pdf)
- Preprint on a low-resource language (Lua, ~7B code models, GGUF): mean pass@1 0.264 at 2-bit, 0.409 at 4-bit, 0.431 at 8-bit; 4-bit 7B models outperform unquantized 1-3B models of similar size — [arXiv 2410.14766](https://arxiv.org/html/2410.14766v1)
- Peer-reviewed proof of concept: quantization effects are architecture-dependent; some models collapsed to 0% pass rate under AWQ 4/8-bit while others were unaffected — [Melin et al.](https://doi.org/10.1145/3786175.3788343)

Serving stack
- vLLM automatic prefix caching reuses KV for the longest run of full cached blocks; it speeds prefill only, not decode. In vLLM V1 it costs under 1% throughput at 0% hit rate and is on by default — [vLLM APC docs](https://docs.vllm.ai/en/stable/features/automatic_prefix_caching/); [vLLM V1 blog, 27/01/2025](https://vllm.ai/blog/2025-01-27-v1-alpha-release)
- Vendor benchmark (AMD + vLLM, 12/2024): prefix caching cut P99 latency 1.3-5.4x for Llama-3.1-70B on long sequences — [AMD technical article](https://www.amd.com/en/developer/resources/technical-articles/vllm-x-amd-highly-efficient-llm-inference-on-amd-instinct-mi300x-gpus.html)
- vLLM speculative decoding: up to 1.5x with a draft model and up to 2.8x with prompt-lookup (n-gram) decoding at low QPS; at high QPS it slows serving by 1.4-1.8x — [vLLM blog, 17/10/2024](https://vllm.ai/blog/2024-10-17-spec-decode)
- Prefix caching exists across engines: block hashing in vLLM, radix tree in SGLang, block reuse in TensorRT-LLM, per-slot reuse in llama.cpp — [Wenjie Yin blog](https://wenjieyin.com/blog/self-hosting-llm-inference)

On-prem economics
- Cost per MTok = hourly hardware cost / (SLO-compliant tokens/s x utilization x 3600) x 1e6. Illustrative example: $20/hour, 10,000 tok/s gives $0.56/MTok at 100% utilization, $1.85 at 30%, $5.56 at 10%; break-even utilization against a $1/MTok API is 56% (illustrative numbers, not a quote) — [Wenjie Yin blog](https://wenjieyin.com/blog/self-hosting-llm-inference)
- Open-weight parity in an EDA agent: in ORFS-agent, open-weight Kimi K2.5 stayed within 0.24% of Claude Sonnet 4.6 on all three geometric-mean objectives, "enabling private deployment" — [ORFS-agent, arXiv 2506.08332v3](https://arxiv.org/html/2506.08332v3)
- ORFS-agent authors state fine-tuning approaches such as ChatEDA cost at least 10-20x more than their API spend and add serving cost — [ORFS-agent, MLCAD 2025](https://vlsicad.ucsd.edu/Publications/Conferences/417/c417.pdf)
- Vendor claim: Tenstorrent ran the Cadence ChipStack agent on its own hardware for on-prem inference — [Cadence press release, 10/02/2026](https://www.cadence.com/en_US/home/company/newsroom/press-releases/pr/2026/cadence-unleashes-chipstack-ai-super-agent-pioneering-a-new.html)

Verilog/EDA domain models versus frontier models
- EMNLP 2026 Industry (NVIDIA authors), VerilogEval-Human v1 pass@1, single turn, no tools: Claude Opus 4.6 90.8; GPT-5.3 Codex 89.0; Gemini 3.1 Pro 86.3; GPT-5.4 81.7; Claude Sonnet 4.6 76.2; ScaleRTL-32B 75.0; K2-Think RL-finetuned 73.1; CodeV-R1-7B 69.7; GPT-OSS-120B 69.0; Qwen2.5-Coder-32B 15.4 — [Liu et al., EMNLP 2026 Industry](https://aclanthology.org/2026.emnlp-industry.29.pdf)
- Same paper, 262-problem CVDP v1.0.2 slice: K2-Think 16.4% pass@1 / 27.1% pass@10; K2-Think (RL) 16.4% / 31.7%; ScaleRTL 9.2% / 21.8% — [Liu et al., EMNLP 2026 Industry](https://aclanthology.org/2026.emnlp-industry.29.pdf)
- CodeV-R1-7B (NeurIPS 2025): 68.8% pass@1 on VerilogEval v2 spec-to-RTL and 68.0% on RTLLM v2, versus GPT-4o 64.1/56.5, DeepSeek-R1-671B 77.5/64.7, RTLCoder-DS-6.7B 31.1/33.6 — [CodeV-R1](https://proceedings.neurips.cc/paper_files/paper/2025/file/e2f7407b62f152b7fe533fbc077fddb7-Paper-Conference.pdf)
- VeriThoughts (NeurIPS 2025 Datasets and Benchmarks): VeriThoughts-32B 52.0% pass@1 on VerilogEval versus Claude 3.7 Sonnet 66.3%, GPT-4o 56.3%, RTLCoder-DeepSeek-7B 39.7%; o3 reached 74.4% — [VeriThoughts](https://proceedings.neurips.cc/paper_files/paper/2025/file/0c946accd3ccc88c09dfae7e1cd40ffe-Paper-Datasets_and_Benchmarks_Track.pdf)
- VeriReason (GLSVLSI 2026): VeriReason-Qwen2.5-7B 69.8% / 47.9% pass@1 on VerilogEval-Machine/Human; reported figures for ChipNeMo-70B 53.8/27.6, VeriGen-16B 44.0/30.3, RTLCoder 37.2/16.9, GPT-4-Turbo 72.5/64.3 — [VeriReason](https://dl.acm.org/doi/pdf/10.1145/3787109.3815310)
- CVDP (NVIDIA preprint, 06/2025; 783 problems, 13 categories): best model reached 34% pass@1 on code generation (Claude 3.7 Sonnet 33.56%, GPT-4.1 28.91%, Llama 3.1 405B 22.79%); testbench and assertion generation were far lower (3-25%) — [CVDP, arXiv 2506.14074](https://arxiv.org/pdf/2506.14074)
- ChatEDA (TCAD 2024) fine-tuned its own model (AutoMage) for RTL-to-GDSII flow scripting and reported it outperformed GPT-4 on that task — [ChatEDA](https://www.cse.cuhk.edu.hk/~byu/papers/J115-TCAD2024-ChatEDA.pdf)

### Inferences
- For an on-prem RTL agent, a 4-bit-quantized 32-70B general or reasoning model is a better default than an unquantized 7B one; use GPTQ-style 4-bit with good calibration or 8-bit when GPU memory allows, and re-test on the team's own Verilog set since architecture sensitivity varies.
- Small RTL-specialized models (CodeV-R1-7B class) are plausible cheap workers for module-level spec-to-RTL with a compile/simulate check, but the CVDP results suggest they should not own verification, module reuse or multi-file agentic tasks.
- Self-hosting is justified mainly by IP confidentiality; on cost alone it needs sustained high utilization, which bursty design-team usage rarely reaches without overnight batch jobs.
- Agent loops over tool logs are prefill-heavy, so prefix caching plus session-sticky routing matters more on-prem than speculative decoding; n-gram speculative decoding may help for edit-style RTL output that copies much of its input, at low concurrency only.

### Gaps
- No study measuring quantization impact specifically on Verilog generation was found.
- No 2026 CVDP full-benchmark numbers for current frontier models (GPT-6.x, Gemini 4, Claude 5.x) were found; the frontier VerilogEval numbers above are for early-2026 models.
- No rigorous public TCO comparison of on-prem GPU inference versus API for an EDA team was found; the break-even figures above are illustrative.
- TGI and TensorRT-LLM head-to-head throughput numbers were not retrieved.

## 5. Token reduction: compaction, tool-output handling, semantic caching, code execution

### Takeaway
The largest verified token savings come from keeping bulky intermediate data out of the model's context (code execution/programmatic tool calling, on-demand tool loading), reported at 37% on average and up to 98.7% in one workflow. Semantic caching saves tokens but serves wrong answers at rates that are unacceptable for engineering decisions unless verified.

### Cited Findings
- Vendor-reported (Anthropic, 24/11/2025): programmatic tool calling cut average usage from 43,588 to 27,297 tokens (37%) on complex research tasks, with accuracy gains (25.6% -> 28.5%; 46.5% -> 51.2%); 20+ tool calls in one code block remove 19+ inference passes — [Anthropic advanced tool use](https://www.anthropic.com/research/advanced-tool-use)
- Same post: loading 50+ MCP tools up front cost ~77K tokens before work begins; the tool search tool reduced this to ~8.7K (85% reduction) and improved tool-selection accuracy (Opus 4.5: 79.5% -> 88.1%) — [Anthropic advanced tool use](https://www.anthropic.com/research/advanced-tool-use)
- Vendor-reported (04/11/2025): presenting MCP servers as code APIs cut one workflow from 150,000 to 2,000 tokens (98.7%); this is a single best-case workflow, not an average — [Anthropic code execution with MCP](https://www.anthropic.com/research/code-execution-with-mcp)
- Anthropic's cost guide cites 24% fewer input tokens on agentic search benchmarks from programmatic tool calling, with a higher score — [Anthropic programmatic tool calling docs](https://platform.claude.com/docs/en/agents-and-tools/tool-use/programmatic-tool-calling)
- Programmatic tool calling is incompatible with strict tool schemas, forced tool choice and MCP tools — [Anthropic programmatic tool calling docs](https://platform.claude.com/docs/en/agents-and-tools/tool-use/programmatic-tool-calling)
- Server-side compaction summarizes earlier context near a threshold (default 150K tokens); context editing clears old tool results instead of summarizing. Both are betas — [Anthropic compaction docs](https://platform.claude.com/docs/en/build-with-claude/compaction)
- Trade-off: summarizing or pruning old tool calls breaks cached history; OpenAI lists compaction as a prefix-changing setting — [arXiv 2601.06007](https://arxiv.org/html/2601.06007v2); [OpenAI prompt caching guide](https://developers.openai.com/api/docs/guides/prompt-caching)
- Manus recommends masking tools rather than removing them and treating the file system as external memory to keep context append-only — [Manus blog](https://manus.im/blog/Context-Engineering-for-AI-Agents-Lessons-from-Building-Manus)
- Sub-agents absorb heavy tool results and return a short summary, but start a fresh prefix with no cache shared with the parent — [Anthropic context engineering](https://www.anthropic.com/research/effective-context-engineering-for-ai-agents)
- ORFS-agent used JSON structured outputs to emit 25 parameter sets per iteration in a fixed format — [ORFS-agent, arXiv 2506.08332v3](https://arxiv.org/html/2506.08332v3)

Semantic caching risks
- Preprint (11/2026, ~210K requests): a loose static similarity threshold serves a wrong answer on 11-34% of requests; tightening to 0.99 cuts error to 1.4-2.7% but hit rate falls to 11-36%. vCache-style guarantees hold error well under target but yield hit rates of only a few percent — [Xin and Abouelseoud, arXiv 2611.40702](https://arxiv.org/abs/2611.40702)
- Peer-reviewed (IEEE Access 2026, 46,214 pairs): no threshold removes errors where a minimal edit changes the answer (entity substitution, scope, negation); best single threshold leaves 19-50% balanced error across change types; at threshold 0.9, 9-12% wrong answers and 37% order-dependent answers; an LLM verifier removes most false hits — [Cliffs and Slopes](https://doi.org/10.1109/access.2026.3754271)
- MeanCache (2024-2025): GPTCache produced 233 false hits per 1,000 queries (precision 0.52) versus 89 for MeanCache (precision 0.72), and GPTCache ignores conversational context — [MeanCache, arXiv 2403.02694](https://arxiv.org/html/2403.02694v4)
- Peer-reviewed (MDPI, 10/2026): semantic caching avoided 91.7-92.3% of modeled token cost on a multiple-choice workload but concentrated repeated wrong answers on popular keys — [Allahwerdi et al.](https://doi.org/10.3390/make8110346)

### Inferences
- EDA logs are the obvious target: a synthesis or P&R log can be megabytes. Have the agent run a parser script (grep/awk/Python on the report, or programmatic tool calling) and return only WNS/TNS, top violating paths, DRC counts and the specific error lines.
- Semantic caching is a poor fit for EDA queries, which differ by exactly the minimal edits that break it (a clock period, a corner, a net name, a negation). Use exact-match caching keyed on a hash of inputs (RTL + constraints + tool version + parameters) for tool results, and provider prompt caching for the LLM side.
- Compaction and cache hits pull in opposite directions; compact at natural boundaries (after a flow stage completes, while a long tool run is in progress and the cache would expire anyway) rather than every turn.
- Persist stage results to files or a database and re-read on demand rather than carrying them in context across the whole flow.

### Gaps
- No published token-reduction measurement on EDA log or report handling was found.
- The 84% token reduction figure sometimes quoted for Anthropic context editing was not verified in this session.
- Published guidance on hard caps for agent count and turn count is qualitative; no quantitative optimum was found.

## 6. Parallelism, latency and multi-agent token multipliers

### Takeaway
Parallel sub-agents and parallel tool calls cut wall-clock time sharply (up to 90% in one vendor report) but multiply tokens: about 15x chat for multi-agent versus about 4x for a single agent, and 1.6-6.2x a single agent at matched performance. Multi-agent pays on parallelizable, breadth-first work and hurts on sequential reasoning.

### Cited Findings
- Vendor-reported (Anthropic, 13/06/2025): agents use about 4x more tokens than chat and multi-agent systems about 15x; token usage alone explained 80% of performance variance on BrowseComp — [Anthropic multi-agent research system](https://www.anthropic.com/research/multi-agent-research-system)
- Same post: 3-5 parallel sub-agents plus 3+ parallel tool calls per sub-agent cut research time by up to 90% on complex queries; the authors note most coding tasks have fewer parallelizable parts and that tightly coupled tasks are a poor fit — [Anthropic multi-agent research system](https://www.anthropic.com/research/multi-agent-research-system)
- Preprint (Google Research/DeepMind/MIT, 12/2025; 180 configurations): multi-agent overhead was 58% (independent), 285% (centralized), 263% (decentralized), 515% (hybrid), i.e. 1.6-6.2x single-agent token budgets at matched performance — [Kim et al., arXiv 2512.08296](https://arxiv.org/abs/2512.08296)
- Same study: centralized coordination improved a parallelizable finance task by 80.9%, but every multi-agent variant degraded a sequential planning task by 39-70%; mean effect across benchmarks was -3.5%; coordination gives diminishing or negative returns once the single-agent baseline exceeds ~45%; independent agents amplify errors 17.2x versus 4.4x under centralized coordination; tool-heavy tasks suffer most under fixed budgets — [Kim et al., arXiv 2512.08296](https://arxiv.org/abs/2512.08296)
- Parallel tool use is on by default on Claude; all results must be returned in a single message or the model stops making parallel calls — [Anthropic tool use docs](https://platform.claude.com/docs/en/agents-and-tools/tool-use/overview)
- Anthropic fast mode: up to 2.5x output tokens per second at premium pricing; Opus 5.5 fast is $8/$40 per MTok (2x standard), Fable 5.2 fast $16/$80; switching speed invalidates the prompt cache; not available with batch (figures cached 03/11/2026) — [Anthropic fast mode docs](https://platform.claude.com/docs/en/build-with-claude/fast-mode)
- Prompt caching improves TTFT 13-31% in agent sessions, up to 60% at a 50K-token prompt on GPT-4o — [arXiv 2601.06007](https://arxiv.org/html/2601.06007v2)
- Task budgets (Anthropic beta) give the model a token ceiling for a whole agentic loop so it paces itself; minimum 20,000 tokens — [Anthropic task budgets docs](https://platform.claude.com/docs/en/build-with-claude/task-budgets)
- EDA example of parallelism at the tool level: ORFS-agent defines one iteration as 25 parallel flow runs (12 for JPEG), each on 4 vCPUs, on a 112-vCPU machine — [ORFS-agent, arXiv 2506.08332v3](https://arxiv.org/html/2506.08332v3)
- In EDA tuning loops the LLM is a small share of wall time: under 3% for LLM calls versus ~85% for quick EDA evaluations in StateTune — [StateTune](https://doi.org/10.1145/3831252.3834031)

### Inferences
- In VLSI flows, LLM latency features (fast mode, speculative decoding, streaming) matter for interactive RTL/debug work but are nearly irrelevant in implementation loops where the tool run is 85-98% of wall time. There, parallelism should be spent on concurrent EDA runs (bounded by licences and cores), with one LLM call proposing a batch of candidates.
- Multi-agent fits breadth-first VLSI work: per-block or per-module analysis, exploring independent parameter regions, triaging many failing tests. It fits poorly on sequential, tightly coupled work such as timing closure on one block, where a single agent with persistent state is likely better.
- Prefer centralized orchestration over independent agents to limit error propagation, and cap sub-agent count and turns with explicit budgets.

### Gaps
- No measured token multiplier for a multi-agent EDA system versus a single-agent EDA baseline was found.
- The 4x/15x and 90% figures are vendor-reported from one product; the Google study is a preprint.
- No data on early-stopping policies for agents in EDA beyond optimizer-level promotion rules.

## 7. EDA-specific economics: LLM cost versus tool runs, and cutting expensive invocations

### Takeaway
In published LLM-guided flow tuners, LLM spend is tens of dollars and under 3% of wall time, while EDA runs take 75-98% of the time; the economically meaningful optimization is reducing the number and fidelity of tool runs. Peer-reviewed systems do this with LLM proposals plus Bayesian optimization, multi-fidelity promotion, retrieval/warm start and persistent memory, reporting 40% fewer iterations or less than half the runtime at equal or better QoR.

### Cited Findings

LLM cost versus tool cost
- ORFS-agent (MLCAD 2025): all experiments including failed runs cost US$48 in API fees on Claude Sonnet 3.5; slides state under $50 at run time and under $10 at later prices — [ORFS-agent paper](https://vlsicad.ucsd.edu/Publications/Conferences/417/c417.pdf); [slides](https://vlsicad.ucsd.edu/Publications/Conferences/417/c417_slides.pdf)
- StateTune (peer-reviewed, 08/2026; Cadence Genus/Innovus): reasoning call ~15 s, under 2% of wall time; retrieval + generation ~5 s, under 1%; quick EDA evaluation (to CTS) ~8 minutes, ~85% of wall time; full evaluation (to route) ~45 minutes; ~6.0M total tokens for the six-benchmark suite (74% prompt); budget 192 thread-hours per benchmark — [StateTune](https://doi.org/10.1145/3831252.3834031)
- RankTuner (TCAD 2026): physical design is 75.5% and synthesis 23.15% of total tuning runtime; initialization and optimization about 1.25% — [RankTuner](http://www.cse.cuhk.edu.hk/~byu/papers/J181-TCAD2026-RankTuner.pdf)
- HyBO (TCAD 2026): optimizer time ~2 minutes per iteration versus EDA evaluation of "a few hours or more" — [HyBO](http://www.cse.cuhk.edu.hk/~byu/papers/J159-TCAD2026-HyBO.pdf)
- Cadence executive, via trade press (30/09/2026): some implementation tool runtimes are "days to weeks", and a tool call returning in "hours to days" is a different problem for agents — [Tom's Hardware](https://www.tomshardware.com/tech-industry/semiconductors/the-state-of-agentic-ai-in-chip-design-tools-in-2026-cadence-synopsys-and-siemens-all-pitch-autonomous-engineers)

Peer-reviewed results on reducing tool invocations
- ORFS-agent: 13.2% average improvement in wirelength or effective clock period over default ORFS; better than OR-AutoTuner on 12 of 24 metrics with 40% fewer iterations (600 vs 1,000); giving the agent Bayesian-optimization tools beat the no-tool agent in 5 of 6 cases — [ORFS-agent paper](https://vlsicad.ucsd.edu/Publications/Conferences/417/c417.pdf)
- ORFS-agent v3 (preprint, 04/2026): Sonnet 4.6 and Kimi K2.5 improve geometric-mean wirelength, clock period and co-optimization objectives by up to 1.0%, 1.3% and 2.7% over OR-AutoTuner with 40% fewer iterations; retrieval tools speed early convergence but do not improve final endpoints — [arXiv 2506.08332v3](https://arxiv.org/html/2506.08332v3)
- StateTune: best final hypervolume on all six benchmark blocks against BO (qEHVI), Optuna-TPE, RankTuner and CROP (e.g. +33.7% over Optuna-TPE on ASAP7-JPEG; +0.7% to +3.3% elsewhere). Removing persistent memory costs 58.5% of hypervolume; removing EHVI runtime-aware promotion drops top-region hit rate from 34.29% to 8.57% — [StateTune](https://doi.org/10.1145/3831252.3834031)
- StateTune's multi-fidelity design: a Gaussian-process surrogate over quick (CTS) and full (route) results ranks candidates by expected Pareto gain per unit of predicted runtime, and only promoted candidates get a full run — [StateTune](https://doi.org/10.1145/3831252.3834031)
- AstroTune (ISPD 2026; Design Compiler + Innovus, 33 parameters, 7 stages): ~14% better QoR score than the next best method in less than half the running time (633 minutes versus 1,351-1,923 for baselines); retrieval-based warm start improved the initial QoR on all six test designs — [AstroTune](https://doi.org/10.1145/3764386.3779579); [paper PDF](https://jpan.me/files/ISPD26_AstroTune.pdf)
- CROP (ICCAD 2025): retrieval of similar circuits plus LLM-guided search reached better QoR with fewer iterations on industrial designs, including 9.9% power reduction — [CROP, arXiv 2507.02128](https://arxiv.org/abs/2507.02128)
- Retrieval-augmented agent with surrogate QoR estimation (SPIE, 02/12/2026): composite QoR 0.703 versus 0.742 for Bayesian optimization on OpenROAD (p=0.021) and 13.6% constraint-violation rate; on CircuitNet, Bayesian optimization was slightly better on QoR — [Xie, SPIE](https://doi.org/10.1117/12.3135462)

Vendor claims (not independently measured)
- Cadence Cerebrus AI Studio: 5-10x faster chip delivery, up to 10x engineering productivity, up to 20% PPA improvement; Samsung quotes of 4x productivity and 8-11% PPA improvement on SoC subsystems; Cerebrus used in more than a thousand production designs since 2021 — [Cadence product page](https://www.cadence.com/en_US/home/tools/digital-design-and-signoff/soc-implementation-and-floorplanning/cadence-cerebrus-ai-studio.html)
- Cadence ChipStack AI Super Agent (10/02/2026): up to 10x productivity for design/testbench coding, test planning, regression and debug; Altera ~10x less verification effort "in some areas"; Tenstorrent up to 4x faster formal verification over a three-month, three-block evaluation — [Cadence press release](https://www.cadence.com/en_US/home/company/newsroom/press-releases/pr/2026/cadence-unleashes-chipstack-ai-super-agent-pioneering-a-new.html)
- Tenstorrent case detail: one block's verification fell from ~104 hours to under 20; over 100 hours saved in total — [Cadence success story, 29/09/2026](https://www.cadence.com/en_US/home/resources/success-stories/how-tenstorrent-accelerates-its-ai-chip-development.html)
- Cadence RTL Generation Agent (22/09/2026): average 24% area and 18% power reduction versus pure foundation-model code generation in early evaluations — [Cadence press release](https://www.cadence.com/en_US/home/company/newsroom/press-releases/pr/2026/cadence-expands-chipstack-ai-super-agent-with-a-new-agent-for.html)
- Trade-press summary of 2026 vendor claims: Cadence over 40x on one RTL validation loop (five weeks to under a day); Synopsys 2x, up to 5x on spec-to-verified-RTL, up to 50x validated-RTL time with 20% more coverage versus its own non-agentic flow, 25-40% debug cycle time; Synopsys customer-reported 2x token efficiency versus the customer's own agents; Siemens more than 10x and 5-10x lower token cost on library characterization. The article notes all figures are the vendors' or customers' own, against differing baselines — [Tom's Hardware, 30/09/2026](https://www.tomshardware.com/tech-industry/semiconductors/the-state-of-agentic-ai-in-chip-design-tools-in-2026-cadence-synopsys-and-siemens-all-pitch-autonomous-engineers)
- Synopsys DSO.ai (secondary summary of Synopsys releases): 100 commercial tapeouts by 02/2023 with more than 3x productivity and up to 25% lower power as upper bounds; SK hynix 15% cell-area and 5% die reduction; "hundreds of tapeouts" and more than 10% PPA, up to 10x turnaround by 03/2024. The analysis notes parallel exploration cuts calendar time while increasing machine and licence consumption, and vendors rarely disclose compute-hours or licence-hours — [Silicon and Systems analysis, 17/02/2026](https://siliconandsystems.com/en/articles/ai-eda-commercial-tapeouts/)

### Inferences
- Rough order of magnitude from StateTune's own numbers: 6.0M tokens (74% input) at Sonnet 5.5 list prices of $2/$10 per MTok would be about $25 for the whole six-benchmark suite, against 6 x 192 = 1,152 EDA thread-hours. LLM spend is negligible next to compute, before counting licences; one avoided full P&R run pays for many LLM calls.
- The right objective for a VLSI agent is therefore QoR per tool-hour (or per licence-hour), not tokens. Spending more tokens or higher effort to pick better candidates is rational if it removes even a few runs. LLM cost optimization matters mostly in the front end (RTL generation, verification, debug), where loops are fast and token-heavy.
- A practical recipe supported by the cited systems: (1) warm start from retrieved similar designs; (2) the LLM proposes batches of candidates into a Bayesian-optimization or surrogate filter; (3) run quick-fidelity stages first and promote only top candidates to full runs; (4) keep a persistent, evidence-gated memory of results; (5) hash-cache tool results and reuse stage checkpoints for incremental flows.
- Open-weight models reaching parity in ORFS-agent suggests flow tuning is a good first on-prem workload: prompts are short, structured and not latency-sensitive.

### Gaps
- No public figures for commercial EDA licence cost per run were found; licence pricing is not published, so a dollar comparison of LLM cost versus licence cost per run cannot be sourced.
- No published LLM token or cost figures from DSO.ai, Cerebrus, ChipStack or Synopsys agent deployments were found beyond the "2x token efficiency" and "5-10x lower token cost" vendor statements.
- DSO.ai figures above come from a secondary analysis, not directly from Synopsys releases in this session.
- No peer-reviewed study of result caching or incremental-flow reuse inside an LLM agent loop was found; the recommendation is inferred from multi-fidelity results.
- Peer-reviewed tuners were tested on small blocks (IBEX, AES, JPEG, small RISC-V cores); behaviour on multi-million-instance designs with day-long runs is unreported.
