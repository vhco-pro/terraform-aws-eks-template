# Repository instructions

Read the personal conventions at
https://github.com/vhco-pro/docs/blob/d82877386697abc5ecaa7d3cadac967072e833d9/AGENTS.md
and follow the task routes there before implementation.

Use `conventions/terraform-opentofu.md` for HCL and `conventions/delivery.md`
and `knowledge/shared-delivery.md` for CI and releases.

## Local checks

Run `scripts/verify.sh` before pushing, using the versions in `.tool-versions`.
Enable the staged Terraform format check with `git config core.hooksPath .githooks`.
Regenerate the module reference with `terraform-docs .` after changing inputs,
providers, resources or outputs. Commit provider lockfiles for the deployable
examples. Run the hosted checks on pull requests and on the exact default-branch commit before tagging or publishing. The verification script checks disposable copies without initializing an AWS backend.
