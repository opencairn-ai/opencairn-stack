# Security

## Report a vulnerability

Email <security@opencairn.ai> to report a suspected vulnerability in the OpenCairn stack.
If you do not know whether the flaw is in OpenCairn or in a third-party component, use the same address.
You can also use the private **Report a vulnerability** form on the **Security** tab.
Keep details out of public issues and pull requests.

Send what you know.

- What you found and who or what could be affected.
- The OpenCairn version or commit and the versions of relevant components.
- Steps to reproduce, if known. Include the recipe and any relevant local changes.

A proof of concept is optional. Leave out `.env` files, credentials, and private data.

## Scope

**Stack setup & integration.** OpenCairn handles flaws in its code, setup scripts, recipes, default settings, and connections between components.

**Third-party components.** For a flaw in a component itself, follow that project's private reporting instructions.
If you cannot find a private channel, email <security@opencairn.ai>.
If OpenCairn also needs a fix, email <security@opencairn.ai> to tell us how the stack is affected.
Do not open a public issue until the flaw is fixed.

For ordinary setup or integration bugs, [open a public bug report](https://github.com/opencairn-ai/opencairn-stack/issues/new?template=bug_report.md).

## What to expect

We acknowledge reports when we can. After review, we tell you what we plan to do. We have no fixed deadline for a reply or a fix.

If we fix the issue, we ask whether you want public credit and which name or handle to use.
