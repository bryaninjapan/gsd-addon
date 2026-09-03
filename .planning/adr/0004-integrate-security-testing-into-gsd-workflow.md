# ADR-0004: Integrate Security Testing into GSD Workflow

## Context

As we build more AI-powered applications using the GSD workflow, security has become a critical concern. We need to integrate security testing into our development process without disrupting the established phase-gate workflow. The challenge is to catch vulnerabilities early (shift-left) while maintaining the efficiency of our existing GSD phases.

## Decision

We will integrate security testing as a **security gate** within the existing GSD workflow, specifically between phase execution and verification. This creates a lightweight security checkpoint that runs automated scans without requiring a separate phase.

### Implementation Strategy

1. **Extend `gsd-verify-work`** with a security verification checklist
2. **Create `gsd-security-scan` skill** for specialized security scanning
3. **Integrate security tools**:
   - Semgrep for SAST (Static Application Security Testing)
   - TruffleHog for secrets detection
   - Nuclei for vulnerability scanning
4. **Add security scan as a mandatory step** in verify-work

### Why this approach?

- **Minimal disruption**: Uses existing verify-work gate rather than adding new phases
- **Composability**: Can be disabled per-project if not needed
- **Incremental adoption**: Projects can start with just one tool and add more
- **Cost-effective**: Automated scans are fast and cheap compared to manual pen testing
- **Aligns with GSD philosophy**: Keeps the workflow simple and phase-based

## Alternatives Considered

### Option 1: Separate Security Phase
- Create a dedicated "Security Hardening" phase before verification
- **Rejected**: Too heavy-weight, adds complexity to workflow

### Option 2: Manual Security Review
- Add security review as a manual step in verify-work
- **Rejected**: Inconsistent, depends on human expertise, hard to scale

### Option 3: Post-Shipment Security Testing
- Run security scans after shipping
- **Rejected**: Too late, expensive to fix, violates shift-left principle

## Consequences

### Positive
- Vulnerabilities caught before shipping
- Consistent security baseline across projects
- Easy to adopt (no workflow restructuring)
- Tools are open-source and free
- Automated scans provide objective security metrics

### Negative
- Adds ~30-60 seconds to verify-work
- May produce false positives requiring triage
- Requires initial setup (API keys, tool installation)
- May slow down rapid prototyping

### Mitigations
- Run security scans in parallel with other verification steps
- Provide clear guidance on ignoring false positives
- Document setup requirements in PROJECT.md template
- Allow security gate to be skipped for prototype phases

## Status

**Proposed** — Awaiting review and approval from project stakeholders.

## Related

- [[gsd-verify-work]]
- [[gsd-code-review]]
- [[gsd-audit-fix]]
- [[semgrep]]
- [[trufflehog]]
- [[nuclei]]

## References

- [Red-Team AI](https://github.com/votal-ai-hq/ai-red-teaming) — White-box red teaming framework
- [OWASP Top 10](https://owasp.org/www-project-top-10/) — Web application security risks
- [Shift-Left Security](https://www.threatgrid.com/blog/shift-left-security/) — Security testing earlier in development
