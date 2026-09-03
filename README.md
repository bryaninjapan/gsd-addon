# GSD Addon

**A comprehensive testing and deployment orchestration framework for the GSD (General-Soldier) methodology**

Version: 1.0.0  
Status: Production Ready

---

## 🎯 What is GSD Addon?

GSD Addon provides:

- **🧪 Test Orchestration** — YAML-based workflow definitions for automated testing across environments
- **📦 Dispatch System** — Automated code execution with smart tool routing (OpenCode vs Claude)
- **🌍 Multi-Environment Support** — Same workflows run on local/docker/staging/production
- **⚙️ Global Commands** — `gsd-test`, `gsd-dispatch`, `gsd-config` available in any project
- **🔄 Cross-Project Reusability** — Define once, use everywhere

---

## ⚡ Quick Answer: Do I Need to Reinstall?

| Scenario | Reinstall? | When? |
|----------|-----------|-------|
| Modify `/Documents/gsd-addon` locally | ❌ No | Changes apply immediately |
| Modify `~/.claude/gsd-addon/` directly | ❌ No | But sync back to source! |
| Pull new changes from GitHub | ✅ Yes | After `git pull`, run `bash install.sh` |
| Use in another project | ❌ No | All projects share global version |

**👉 See [DEVELOPMENT-WORKFLOW.md](./DEVELOPMENT-WORKFLOW.md) for detailed development guide.**

---

## 📦 Installation

### Quick Start (3 minutes)

```bash
# Clone this repository
git clone https://github.com/bryaninjapan/gsd-addon.git
cd gsd-addon

# Run installation
bash install.sh

# Verify
gsd-config verify
```

### What Gets Installed

- Global commands in `~/.local/bin/` (`gsd-dispatch`, `gsd-test`, `gsd-addon-config`, `gsd-dispatch-debug`, `gsd-dispatch-finalize`)
- Framework in `~/.claude/gsd-addon/`
- Configuration system with auto-discovery

### Add to PATH

```bash
# Add to ~/.bashrc or ~/.zshrc
export PATH="$PATH:$HOME/.local/bin"

# Reload
source ~/.bashrc
```

---

## 🚀 Usage

### Initialize a Project

```bash
cd my-project
gsd-config init
```

Creates:
- `.gsd-test/` — Project-specific overrides (optional)
- `.gsd-test.config` — Project configuration

### Run Tests

```bash
# Use global workflow
gsd-test --workflow booking-e2e.workflow.yml

# Use project-specific workflow
gsd-test --workflow my-custom-test.workflow.yml --env staging

# Save results
gsd-test --workflow booking-e2e.workflow.yml --output results.json
```

### Run Dispatch

#### Command-line Usage

```bash
gsd-dispatch 1 local      # Phase 1, local environment
gsd-dispatch 2 staging    # Phase 2, staging environment
```

#### Using gsd-dispatch with Claude Code (Recommended)

The dispatch system is integrated with Claude Code's Skill system for seamless phase execution:

```bash
# From Claude Code, use the gsd-dispatch skill
/gsd-dispatch MODE=execute PHASE=16
/gsd-dispatch MODE=plan PHASE=11
/gsd-dispatch MODE=verify PHASE=16a
```

**Available Modes:**
- `MODE=research` — Research phase implementation approach
- `MODE=plan` — Plan phase (generate PLAN.md)
- `MODE=check` — Validate PLAN.md quality
- `MODE=revise` — Revise PLAN.md based on feedback
- `MODE=execute` — Execute PLAN.md (generate SUMMARY.md + commits)
- `MODE=code-review` — Review executed commits
- `MODE=verify` — Verify success criteria
- `MODE=pattern-map` — Analyze existing code patterns

**Direct Bash invocation** (if not using Skill system):

```bash
# MODE environment variable must be explicitly set
MODE=execute ./scripts/gsd-dispatch.sh 11
MODE=plan ./scripts/gsd-dispatch.sh 16
MODE=verify ./scripts/gsd-dispatch.sh 16.1
```

**CRITICAL**: `MODE` is mandatory — no defaults allowed. The script will fail if MODE is not explicitly set.

#### Model Configuration

The dispatch system uses AI agents (soldiers) to execute phases. Models are selected with this priority:

**Priority (highest → lowest):**
1. CLI argument: `./scripts/gsd-dispatch.sh 8 opencode-go/kimi-k2.6`
2. Environment variable: `MODEL="opencode-go/deepseek-v4-flash" ./scripts/gsd-dispatch.sh 8`
3. OpenCode config: `~/.config/opencode/opencode.json` (model field)
4. Default: `agnes-2.5-flash`

```bash
# Use OpenCode config (recommended for consistency)
MODE=execute ./scripts/gsd-dispatch.sh 8

# Override with environment variable (temporary)
MODE=execute MODEL="opencode-go/deepseek-v4-flash" ./scripts/gsd-dispatch.sh 8

# Override with CLI argument (one-time override)
./scripts/gsd-dispatch.sh 8 opencode-go/kimi-k2.6

# Control reasoning effort
VARIANT=minimal ./scripts/gsd-dispatch.sh 8  # faster, cheaper
VARIANT=high ./scripts/gsd-dispatch.sh 8     # default
VARIANT=max ./scripts/gsd-dispatch.sh 8      # slowest, best reasoning

# Cross-project dispatch
TARGET_DIR=/path/to/project MODE=execute ./scripts/gsd-dispatch.sh 16
```

**Available Models** (via OpenCode integrations):
- `agnes-2.5-flash` — Default (Hermes/Agnes)
- `opencode-go/deepseek-v4-flash` — DeepSeek (OpenCode)
- `opencode-go/kimi-k2.6` — Kimi (OpenCode)
- Any model available in your configured providers

**Setting OpenCode Default Model:**
Edit `~/.config/opencode/opencode.json`:
```json
{
  "model": "opencode-go/deepseek-v4-flash",
  ...
}
```

#### Additional Options

- `VARIANT` — Reasoning effort: `high` (default), `max`, or `minimal`
- `TARGET_DIR` — Cross-project dispatch target (default: git root)
- `SERVER_URL` — Shared server URL for distributed dispatch
- `DISPATCH_LOG_LEVEL` — Debug level: `DEBUG` (default), `INFO`, `WARN`, `ERROR`
- `DISPATCH_IDLE_TIMEOUT` — Soft idle timeout seconds (default: 600)

**See** [GSD-DISPATCH-QUICK-GUIDE.md](./GSD-DISPATCH-QUICK-GUIDE.md) **for complete dispatch documentation and troubleshooting.**

### Manage Configuration

```bash
gsd-config show           # Display current configuration
gsd-config verify         # Verify framework installation
gsd-config init           # Initialize project
```

---

## 🏗️ Project Structure

```
gsd-addon/
├── README.md                        # This file
├── LICENSE                          # MIT License
├── CONTRIBUTING.md                  # Contribution guidelines
│
├── gsd-test/                        # Test Orchestration Framework
│   ├── engine/
│   │   ├── workflow_engine.py       # YAML workflow parser
│   │   ├── context.py               # Execution context
│   │   ├── tools.py                 # Tool adapters
│   │   └── __init__.py
│   ├── workflows/
│   │   └── booking-e2e.workflow.yml # Example workflow
│   ├── environments/
│   │   └── environments.yaml        # Environment configurations
│   ├── agents/
│   │   └── gsd-test-orchestrator.md # GSD agent definition
│   ├── cli.py                       # CLI tool
│   ├── README.md
│   ├── TEST-ORCHESTRATION-GUIDE.md
│   ├── QUICK-START.md
│   └── IMPLEMENTATION-SUMMARY.md
│
├── dispatch/
│   └── dispatch.sh                  # Automated dispatch system
│
├── gsd-config.sh                    # Global configuration manager
├── install.sh                       # Installation script
└── GLOBAL-SETUP.md                  # Detailed setup guide
```

---

## 📚 Documentation

- **[QUICK-START.md](./gsd-test/QUICK-START.md)** — 5-minute getting started
- **[GLOBAL-SETUP.md](./GLOBAL-SETUP.md)** — Comprehensive setup guide
- **[TEST-ORCHESTRATION-GUIDE.md](./gsd-test/TEST-ORCHESTRATION-GUIDE.md)** — Complete framework documentation
- **[gsd-test-orchestrator.md](./gsd-test/agents/gsd-test-orchestrator.md)** — GSD integration documentation

---

## 🔄 Environment Support

| Environment | Type | Use Case |
|-------------|------|----------|
| `local` | Wrangler Pages | Local development |
| `docker` | Docker Compose | Containerized testing |
| `staging` | Cloud staging | Pre-production validation |
| `production` | Production | Read-only verification |

Configure in `gsd-test/environments/environments.yaml` or project-level `.gsd-test/environments/`.

---

## 🎯 Global Commands

### gsd-test

Run automated test workflows.

```bash
gsd-test --workflow <name>           # Run test
gsd-test --workflow <name> --env prod # Specify environment
gsd-test --workflow <name> --output out.json  # Save results
gsd-test --workflow <name> --var key=value  # Override variables
```

### gsd-dispatch

Execute GSD dispatch with automatic tool routing.

```bash
gsd-dispatch <phase> <env>           # Run phase in environment
```

Routes to:
- OpenCode (default) — for execution tasks
- Claude — for analysis/planning tasks

### gsd-dispatch-debug

Diagnose the dispatch system (installation, environment, logs, cross-project).

```bash
gsd-dispatch-debug status         # dispatch process + latest status
gsd-dispatch-debug check-env      # environment / PATH checks
gsd-dispatch-debug logs           # inspect latest soldier logs
gsd-dispatch-debug cross-project 3   # cross-project pre-flight checks
gsd-dispatch-debug mode_pending   # list unfinalized dispatches (--json for machine output)
```

### gsd-dispatch-finalize

Turn a dispatch's manifest into a structured event YAML under `.planning/dispatch-logs/`.

```bash
gsd-dispatch-finalize                       # finalize the newest unfinalized dispatch
gsd-dispatch-finalize --project /path       # target a specific project
gsd-dispatch-finalize --dry-run             # print YAML only, no writes
gsd-dispatch-finalize --status failed       # override inferred final_status
```

Cross-project install note: `bash install.sh` installs the `gsd-dispatch-finalize` command into `~/.local/bin/`, so it works from any project.

### gsd-config

Manage GSD configuration.

```bash
gsd-config init                      # Initialize project
gsd-config show                      # Display configuration
gsd-config verify                    # Verify installation
```

---

## 🔧 Workflow Definition

Workflows are defined in YAML:

```yaml
name: "Test Name"
description: "What this tests"

env:
  BASE_URL: "http://localhost:8788"

variables:
  username: "test_user"

jobs:
  setup:
    steps:
      - name: "Start server"
        tool: preview_start
        params:
          name: dev
      
  test:
    needs: [setup]
    steps:
      - name: "Run test"
        tool: bash
        params:
          command: "curl {{ env.BASE_URL }}/api/health"
        assertions:
          - contains: "ok"
```

Features:
- Variable interpolation (`{{ env.VAR }}`, `{{ variables.var }}`)
- Conditional execution (`if:` statements)
- Job dependencies (`needs:` declaration)
- Failure handling and retry
- Assertions and validation

---

## 📊 Integration with GSD

Integrates seamlessly with the GSD (General-Soldier) methodology:

- **Planner** — Define test workflows in phase plans
- **Executor** — Auto-run tests after execution completes
- **Verifier** — Verify phase goals with automated tests
- **Claude** — All agents can invoke test framework

---

## 🤝 Contributing

Contributions welcome! Please:

1. Fork this repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

See [CONTRIBUTING.md](./CONTRIBUTING.md) for guidelines.

---

## 📄 License

This project is licensed under the MIT License — see [LICENSE](./LICENSE) file for details.

---

## 🆘 Support

- **Quick Start**: [QUICK-START.md](./gsd-test/QUICK-START.md)
- **Setup Guide**: [GLOBAL-SETUP.md](./GLOBAL-SETUP.md)
- **Full Documentation**: [TEST-ORCHESTRATION-GUIDE.md](./gsd-test/TEST-ORCHESTRATION-GUIDE.md)
- **Issues**: Open a GitHub issue for bugs and questions

---

## 🚀 Quick Links

- **Repository**: [github.com/bryaninjapan/gsd-addon](https://github.com/bryaninjapan/gsd-addon)
- **Releases**: [Releases](https://github.com/bryaninjapan/gsd-addon/releases)
- **Issues**: [GitHub Issues](https://github.com/bryaninjapan/gsd-addon/issues)

---

**Made with ❤️ for the GSD community**

v1.0.0 | MIT License | 2026
