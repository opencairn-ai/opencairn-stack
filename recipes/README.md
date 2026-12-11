# Recipes

A recipe contains the configuration to serve one model. It uses one model server
and runs on one hardware setup.

## Assumptions

Each recipe assumes one of these conditions:

- The RAM is equal to or larger than the VRAM.
- The hardware has unified memory.

## Directory layout

The path of a recipe shows the four parts of the recipe:

`<HARDWARE_TARGET>/<MODEL_NAME>/<MODEL_PUBLISHER>/<MODEL_SERVER>/`

- `<HARDWARE_TARGET>`: the hardware type.
- `<MODEL_NAME>`: the model name.
- `<MODEL_PUBLISHER>`: the organization that provides the model.
- `<MODEL_SERVER>`: the model server.

## `README.md`

This file describes the recipe and contains the source the recipe is based on,
when available.

## `.env`

This file contains the environment variables for the model and the model server
on the hardware. Set only these variables:

- variables that control the model.
- variables that control the model server.
- variables that are specific to the hardware.

Do not put deployment configuration related variables in this file.

## `model.toml`

This file contains model metadata in the
[models.dev](https://github.com/anomalyco/models.dev) format.

## `model-server-config.yaml`

This file contains the model configuration for the hardware. The model server
reads this file when it starts.

The file holds the server options as YAML keys. The keys are different for each
server:

- `vllm` uses keys such as `model`, `gpu-memory-utilization`, and `max-model-len`.
- `sglang` uses keys such as `mem-fraction-static` and `context-length`.

## `compose.yaml`

This file contains the deployment configuration. It tells the system how to run
the model server.

Use `command` for arguments the model server refuses to read from
`model-server-config.yaml`. For example, `sglang` needs `--model-path` on the
command line.

`compose.yaml` is the only file currently tied to a deployment engine. A future
format will replace this file to have the recipes independent of the deployment
engine.
