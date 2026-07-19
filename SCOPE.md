# SCOPE.md — terraform-aci-local-user

## Design intent

This module manages a single Cisco ACI **local user** (`aci_local_user`, class `aaaUser`, DN
`uni/userext/user-{name}`) together with its **security-domain memberships** (`aci_user_security_domain`,
class `aaaUserDomain`) and the **RBAC roles** granted within each membership (`aci_user_security_domain_role`,
class `aaaUserRole`), as one coherent unit. A local user is a fabric-scoped AAA object — it lives directly
under the AAA security realm (`uni/userext`), not under any tenant — and its security-domain/role
assignments are meaningless without the user they belong to, so all three resources are authored, versioned,
and reviewed together here. The module keeps a freshly created account identifiable
(`orchestrator:terraform` is preserved) and least-privilege by construction: the empty call creates an
account with **no** security-domain membership at all, so it can authenticate but reach nothing until access
is explicitly granted.

## In scope

- `aci_local_user.this` — the local user (single keystone). Includes the metadata tail (`annotation`,
  `name_alias`, `description`), account lifecycle fields (`account_status`, `expires`/`expiration`,
  `pwd_life_time`, `pwd_update_required`, `clear_pwd_history`), contact fields (`email`, `phone`,
  `first_name`, `last_name`), and the certificate/OTP/UNIX-integration fields.
- `aci_user_security_domain.this` — security-domain memberships, created with `for_each` over a typed
  `security_domains` map keyed by security-domain name.
- `aci_user_security_domain_role.this` — RBAC roles within each membership, created with `for_each` over a
  flattened map derived from `security_domains[*].roles`, keyed by a stable `"domain:role"` composite key.

## Out of scope / consumed by DN

- The security domains themselves (the `aaaDomain` objects whose names populate `security_domains` keys) —
  owned by `terraform-aci-security-domain` and consumed **by name**, not by DN (`aci_user_security_domain.name`
  must match an existing `aaaDomain` name, or the reserved value `"all"`).
- Any login-domain / remote-authentication provider (TACACS+, RADIUS, LDAP, SAML) a caller layers on top of
  local authentication — owned by `terraform-aci-tacacs`, `terraform-aci-radius`, `terraform-aci-ldap`,
  `terraform-aci-saml`, and is entirely independent of this module; a local user exists regardless of which
  login domains are also configured.

## Consumes

| Input | Type | Source module |
|---|---|---|
| `local_user` | `object({ name, account_status, annotation, cert_attribute, clear_pwd_history, description, email, expiration, expires, first_name, last_name, name_alias, otpenable, phone, pwd_life_time, pwd_update_required, rbac_string, unix_user_id })` | caller |
| `pwd` | string (sensitive) | caller (out of band) |
| `otpkey` | string (sensitive) | caller (out of band) |
| `security_domains` | `map(object({ annotation, name_alias, description, roles }))` | caller — domain names sourced from `terraform-aci-security-domain` outputs |

The local user is a fabric-scoped AAA object — it takes **no** parent DN, and it never takes credentials or
the APIC URL (those are provider/caller configuration). `pwd` and `otpkey` are the two exceptions: they are
genuine secret *attributes of the managed object itself*, not provider credentials, and are modeled as
separate `sensitive = true` variables rather than fields on `local_user` so the object itself never carries
secret material.

## 🔑 Required APIC Roles & Privileges

- **Create / delete a local user and manage its security-domain memberships:** the `admin` role (or a
  custom role with **AAA** write privilege), scoped to the `all` security domain. User management is a
  fabric-scoped action — an ordinary `tenant-admin` role cannot create or modify local users.
- **Referenced security domains:** **read** on every `aaaDomain` object named in `security_domains` (or the
  reserved `"all"` value, which requires no separate object to exist).

## Cisco ACI Prerequisites

- A reachable APIC (`ACI_URL`) whose version is compatible with the `~> 2.20` provider, configured and
  authenticated by the caller (never in this module).
- In production, the provider set with `insecure = false` and proper CA trust (the provider default
  `insecure = true` is not a safe steady state).
- Any named security domain referenced in `security_domains` (other than `"all"`) must already exist — see
  `terraform-aci-security-domain`.
- The caller's own APIC login must itself hold AAA write privilege to manage other users' accounts.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Local user DN (`uni/userext/user-{name}`) | audit tooling / caller-side reference (fabric-scoped, not a parent DN for other modules) |
| `name` | Local user name | composition / audit |
| `security_domain_dns` | Map of security-domain name → membership DN | audits / downstream reference |
| `security_domain_role_dns` | Map of `"domain:role"` key → role DN | audits / downstream reference |

## Provider gotchas

- `local_user.name` is immutable (force-new) — a change replaces the account entirely, including its
  security-domain memberships and roles.
- `aci_local_user`, `aci_user_security_domain`, and `aci_user_security_domain_role` are all classic (SDKv2)
  resources: boolean-style fields (`clear_pwd_history`, `expires`, `otpenable`, `pwd_update_required`) are
  `yes`/`no` strings under the hood; this module surfaces them as `bool` and renders the string form.
- `aci_user_security_domain` links to its parent local user via `local_user_dn`, and
  `aci_user_security_domain_role` links to its parent membership via `user_domain_dn` — neither resource
  exposes a generic `parent_dn` attribute, so there is no deprecated-vs-current choice to make on these two;
  the named attribute *is* the current one.
- The `pwd` attribute is **write-only in practice**: the provider does not read it back on import, so a
  `terraform import` will never populate or manage the password — only `apply` can set it.
- `expiration` is only meaningful when `expires = true`; the provider expects the format
  `"YYYY-MM-DD HH:MM:SS"`. This module validates that `expiration` is set whenever `expires` is `true`.
- `security_domains` keyed `"all"` grants the user access across every security domain in the fabric —
  treat it as a fabric-administrator grant, not a routine assignment.
- There is no `validate_relation_dn`-style enforcement on `security_domains` keys against `aaaDomain` names
  offline — a typo in a domain name is only caught at `apply` time against a real APIC.

## Design decisions

- Per this module suite's composite convention, the keystone is `aci_local_user.this`; security-domain
  memberships and their roles are `for_each` maps keyed by stable natural keys (domain name, and a
  `"domain:role"` composite key for roles) — never `count`.
- Per this suite's secure-by-default convention, the minimal call creates an account with no security-domain
  membership (least privilege by construction) and `pwd_update_required = true` — a deliberate deviation
  from the provider's own `"no"` default, because forcing a password change at first login is the safer
  posture for a regulated financial-institution fabric.
- Per this suite's secrets convention, `pwd` and `otpkey` are modeled as separate `sensitive = true`
  variables rather than fields on the `local_user` object, are never emitted as outputs, and default to
  `null` so they are provisioned out of band wherever possible.
- Per this suite's type-is-the-contract convention, every closed enum (`account_status`, `priv_type`) is
  validated at plan time against the values confirmed live against the provider schema, and the
  `security_domains[*].roles` nesting is flattened internally so a two-level ACI hierarchy (user → domain →
  role) is expressed with a single `for_each` per resource.
