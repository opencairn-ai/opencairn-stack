# Qwen3.8-Flash-Next-FP8 - vLLM on DGX A100

This recipe uses the vLLM server to serve the Qwen/Qwen3.8-Flash-Next-FP8 model.

## Tested on

- OS: Linux
- CPU: AMD EPYC 7742 64-Core Processor
- RAM: 2.0 TB
- GPU: 8x NVIDIA A100-SXM4-80GB
- VRAM: 80 GB per GPU; 640 GB total

[Base reference](https://recipes.vllm.ai/Qwen/Qwen3.8-Flash-Next?hardware=h100&features=tool_calling%2Creasoning%2Cspec_decoding&kv_offload=simple&variant=fp8&frontend=python&advanced=max_batched_8k%2Cmax_num_seqs_256&strategy=single_node_tep)
