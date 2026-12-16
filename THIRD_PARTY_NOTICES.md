# Third-party notices

OpenCairn is licensed under the [Apache License 2.0](LICENSE).

OpenCairn does not distribute third-party software or model weights. When you start
the stack, Docker pulls the container images from their publishers, and the
model server downloads the model weights from Hugging Face. You accept the
license terms of each component when you pull and run the component.

The following files include material adapted from other projects.

| File                                                                    | Source                                                                                                             | License    |
| ----------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ | ---------- |
| `configs/grafana/provisioning/dashboards/cairn-stack/metrics.json`       | [vLLM example dashboard](https://github.com/vllm-project/vllm/tree/main/examples/observability/prometheus_grafana) | Apache-2.0 |
| `configs/grafana/provisioning/dashboards/cairn-stack/node-exporter.json` | [Node Exporter Full](https://github.com/rfmoz/grafana-dashboards) by rfmoz                                         | Apache-2.0 |
| `configs/grafana/provisioning/dashboards/cairn-stack/dcgm-exporter.json` | [NVIDIA DCGM Exporter Dashboard](https://github.com/NVIDIA/dcgm-exporter/tree/main/grafana) by NVIDIA              | Apache-2.0 |
| `configs/grafana/provisioning/dashboards/cairn-stack/overview.json`      | CPU and Memory panels: [Node Exporter Full](https://github.com/rfmoz/grafana-dashboards/blob/master/prometheus/node-exporter-full.json) by rfmoz. GPU Utilization, Tensor Core Utilization, and GPU Framebuffer Mem Used: [NVIDIA DCGM Exporter Dashboard](https://github.com/NVIDIA/dcgm-exporter/blob/cffaeb8102bc/grafana/dcgm-exporter-dashboard.json) by NVIDIA. | Apache-2.0 |
