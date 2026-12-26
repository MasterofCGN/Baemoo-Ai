# CGN AI System — Product Identity

## Canonical names
- **Platform / project:** CGN AI System
- **First AI model and assistant:** BaeMoo AI

## Naming rules
- Use **CGN AI System** for the platform, application shell, workspace, Factory, orchestration, governance, integrations and deployment environment.
- Use **BaeMoo AI** for the first model identity, assistant persona, model card, model registry entry and model-specific evaluation results.
- Do not use BaeMoo AI as the name of the entire platform.
- Do not use CGN AI System as the model name.

## Compatibility
The current implementation retains legacy `BAEBOO_*` environment variable names, the `baeboo` Python package namespace and `baeboo.db` database filename until a separately tested migration is implemented. These are internal compatibility identifiers, not customer-facing product names.

## Model lifecycle
BaeMoo AI is the first model identity. Its actual base weights, architecture, tokenizer, training data, fine-tuning runs, evaluation scores and serving endpoint must be recorded in the model registry when implemented. A product name alone does not imply that a proprietary foundation model has already been trained.
