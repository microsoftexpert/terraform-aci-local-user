# 💙 Cisco ACI **Local User** Terraform Module

> Manage a Cisco ACI **local user** — a fabric-scoped, locally-authenticated APIC account (class `aaaUser`, DN `uni/userext/user-{name}`) — together with its security-domain memberships and RBAC roles, as a typed, secure-by-default building block targeting `CiscoDevNet/aci ~> 2.20`.

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.3.0-7B42BC?logo=terraform&logoColor=white)
![Provider](https://img.shields.io/badge/CiscoDevNet%2Faci-~%3E%202.20-00BCEB?logo=cisco&logoColor=white)
![Module Version](https://img.shields.io/badge/module-v1.0.0-1F6FEB)
![Type](https://img.shields.io/badge/type-composite-8957E5)
![Resources](https://img.shields.io/badge/resources-3-2E7D32)

## 🧩 Overview

This module manages an ACI local user together with its security-domain memberships and RBAC roles as one coherent, secure-by-default unit:

- 👤 **The local user** (`aci_local_user.this`) — a locally-authenticated APIC administrative account, a fabric-scoped AAA object addressed by the Distinguished Name `uni/userext/user-{name}`.
- 🗂️ **Security-domain memberships** (`aci_user_security_domain.this`, `for_each`) — the security domains this user belongs to, keyed by domain name.
- 🔐 **RBAC roles** (`aci_user_security_domain_role.this`, `for_each`) — the read/write privilege granted within each security-domain membership, keyed by a `"domain:role"` composite key.
- 🛡️ **Least privilege by default** — the minimal call creates an account with **no** security-domain membership (it can authenticate but reach nothing) and forces a password change at first login.
- 🔒 **Secrets kept out of the typed object** — `pwd` and `otpkey` are separate `sensitive = true` variables, never fields on `local_user`, and are never emitted as outputs.
- 🔑 **Scope, not credentials** — the local user is a fabric-root object with no parent DN; authentication and the APIC URL are the caller's provider concern and are never module variables.

> 💡 **Why it matters:** local users are the accounts that operate the fabric itself — every action an operator or automation account takes against APIC traces back to one of these. An account created with no access by default, a forced password change, and security-domain grants that are explicit and auditable is the least-privilege foundation a regulated environment needs for its own administrative surface.

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support
in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules
actively maintained and continually improving. Thank you for being part of the community!

## 🗺️ Where this fits in the family

```mermaid
graph LR
  apic["Cisco APIC fabric (provider auth, out of band)"]:::ext
  lu["terraform-aci-local-user (this module)"]:::this
  aaau["aci_local_user - class aaaUser - DN uni/userext/user-{n}"]:::keystone
  dom["aci_user_security_domain - class aaaUserDomain (for_each)"]:::keystone
  role["aci_user_security_domain_role - class aaaUserRole (for_each)"]:::keystone
  sd["terraform-aci-security-domain"]:::sib
  tacacs["terraform-aci-tacacs"]:::sib
  radius["terraform-aci-radius"]:::sib

  apic -->|"provider configured by caller"| lu
  lu -->|"manages"| aaau
  lu -->|"for_each security_domains"| dom
  lu -->|"for_each roles (flattened)"| role
  sd -->|"security-domain name (by name)"| dom
  tacacs -.->|"independent login domain"| apic
  radius -.->|"independent login domain"| apic

  classDef this fill:#00BCEB,color:#fff,stroke:#00BCEB;
  classDef keystone fill:#0D274D,color:#fff,stroke:#0D274D;
  classDef sib fill:#f5f5f5,color:#333,stroke:#cccccc;
  classDef ext fill:#eeeeff,color:#333,stroke:#9999ff;
```

Unlike tenant-scoped modules, the local user has no parent DN — it is a fabric-root AAA object created directly under `uni/userext`. It references security domains (owned by `terraform-aci-security-domain`) **by name**, not by DN, since `aaaUserDomain.name` must match an existing `aaaDomain` name (or the reserved value `"all"`). Remote-authentication modules (`terraform-aci-tacacs`, `terraform-aci-radius`, `terraform-aci-ldap`, `terraform-aci-saml`) are entirely independent — a local user exists and authenticates regardless of which login domains are also configured.

## 🧬 What this module builds

```mermaid
graph TD
  lui["local_user object (account lifecycle + metadata)"]:::in
  sec["pwd / otpkey (sensitive, separate inputs)"]:::in
  sdm["security_domains map (for_each, nested roles)"]:::in
  this["aci_local_user.this (keystone, aaaUser)"]:::this
  dom["aci_user_security_domain.this (for_each, aaaUserDomain)"]:::this
  role["aci_user_security_domain_role.this (for_each, aaaUserRole)"]:::this
  oid["output: id (user DN)"]:::out
  odom["output: security_domain_dns (map)"]:::out
  orole["output: security_domain_role_dns (map)"]:::out

  lui --> this
  sec --> this
  this --> dom
  sdm --> dom
  dom --> role
  sdm --> role
  this --> oid
  dom --> odom
  role --> orole

  classDef this fill:#00BCEB,color:#fff,stroke:#00BCEB;
  classDef in fill:#f5f5f5,color:#333,stroke:#cccccc;
  classDef out fill:#eeeeff,color:#333,stroke:#9999ff;
```

**Resource inventory**

| Resource | Name | Cardinality | Role |
|---|---|---|---|
| `aci_local_user` | `this` | 1 (keystone) | The local user / locally-authenticated APIC account (`aaaUser`). |
| `aci_user_security_domain` | `this` | 0..N (`for_each` over `security_domains`) | Security-domain memberships for the user (`aaaUserDomain`). |
| `aci_user_security_domain_role` | `this` | 0..N (`for_each` over flattened `security_domains[*].roles`) | RBAC roles granted within each membership (`aaaUserRole`). |

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.3.0` (uses `optional()` object defaults) |
| Provider | `CiscoDevNet/aci ~> 2.20` |
| Provider block | **None in this module** — the caller configures and authenticates the provider (username/password, X.509 signature, or login domain) out of band. |
| Scope | None — the local user is a fabric-root object (no parent DN); it lives under the fixed `uni/userext` container. |

**Schema notes that bite** (verified against the live provider schema):

- 🔒 **`local_user.name` is immutable.** Changing it forces replacement — a brand-new account, and its security-domain memberships and roles go with it. Treat renames as migrations.
- ℹ️ **All three resources in this module are classic (SDKv2) resources.** There are no typed `relation_to_*` attributes here — `aci_user_security_domain` links to its parent via `local_user_dn`, and `aci_user_security_domain_role` links to its parent via `user_domain_dn`. Neither resource exposes a generic `parent_dn` alternative, so there is no deprecated-vs-current attribute choice on these two children; the named attribute is the only (and current) one.
- ⚠️ **Boolean-style fields are `yes`/`no` strings under the hood.** `clear_pwd_history`, `expires`, `otpenable`, and `pwd_update_required` are surfaced as `bool` in this module's inputs and rendered to the provider's string form in `main.tf`.
- 🔒 **`pwd` cannot be imported.** The provider never reads the password back from APIC on `terraform import` — it can only be set via `apply`. Treat any imported local user as having an unmanaged password until you explicitly set `pwd` (or leave it `null` and manage the password out of band).
- ⚠️ **`expiration` requires `expires = true`.** Setting an expiration timestamp with `expires` left `false` has no effect; this module validates that `expiration` is non-null whenever `expires` is `true`.
- ℹ️ **`security_domains` keyed `"all"` is a reserved fabric-wide grant.** It does not correspond to a caller-managed `aaaDomain` object — it grants the user visibility across every security domain in the fabric.
- ⚠️ **No offline validation of domain names against APIC.** A typo in a `security_domains` key is only caught at `apply` time against a real APIC — this module cannot verify a named `aaaDomain` exists without a live fabric.

## 🔑 Required APIC Roles & Privileges

Scope the caller's APIC login to the least privilege this module needs:

- **Create / delete a local user and manage its security-domain memberships:** the `admin` role (or a custom role with **AAA** write privilege), scoped to the `all` security domain. User management is a fabric-scoped action that an ordinary `tenant-admin` role cannot perform.
- **Referenced security domains:** **read** on every `aaaDomain` object named in `security_domains` (the reserved `"all"` value requires no separate object).

The module never sees a credential for the *caller's own* login — authentication is a provider/caller concern supplied out of band (e.g. `ACI_USERNAME` / `ACI_PASSWORD`, or `ACI_PRIVATE_KEY` / `ACI_CERT_NAME` for signature-based auth). The account this module *manages* is a separate, target object.

## Cisco ACI Prerequisites

- A reachable Cisco APIC (`ACI_URL`) whose version is compatible with the `~> 2.20` provider, with the provider configured and authenticated by the caller. In production, set `insecure = false` with proper CA trust — the provider's own default (`insecure = true`) is not a safe steady state.
- Any named security domain referenced in `security_domains` (other than the reserved `"all"`) must already exist — see `terraform-aci-security-domain`.
- The caller's own APIC login must itself hold AAA write privilege in order to create or modify other users' accounts.

## 📁 Module Structure

```
terraform-aci-local-user/
├── providers.tf     # terraform{} + required_providers (aci ~> 2.20); no provider block
├── variables.tf     # local_user object + pwd/otpkey (sensitive) + security_domains map — deeply typed, secure defaults, heredoc schema, validations
├── main.tf          # aci_local_user.this (keystone) + aci_user_security_domain.this + aci_user_security_domain_role.this (for_each children)
├── outputs.tf       # id (the user DN) first, then name, security_domain_dns, security_domain_role_dns
├── README.md        # this document
├── SCOPE.md         # cross-module contract (scope, consumes/emits, roles, prerequisites)
├── LICENSE          # MIT
└── .gitignore       # canonical library ignore set
```

## ⚙️ Quick Start

```hcl
# The caller configures the provider (authentication is out of band).
provider "aci" {
  # username / password, or private_key + cert_name for signature auth;
  # url = "https://apic.example.com"; set insecure = false in production.
}

module "local_user" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-local-user.git?ref=v1.0.0"

  local_user = {
    name = "svc-terraform"
  }
  pwd = var.svc_terraform_initial_password # sensitive, supplied out of band
}

output "local_user_dn" {
  value = module.local_user.id
}
```

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Typical source |
|---|---|---|
| `local_user` | `object({...})` | caller (name + account lifecycle + metadata tail) |
| `pwd` | `string` (sensitive) | caller, provisioned out of band |
| `otpkey` | `string` (sensitive) | caller, provisioned out of band |
| `security_domains` | `map(object({...}))` | caller — domain names sourced from `terraform-aci-security-domain` outputs |

**Emits**

| Output | Description | Consumed by |
|---|---|---|
| `id` | Local user DN (`uni/userext/user-{name}`) | audit tooling / caller-side reference |
| `name` | Local user name | composition / audit |
| `security_domain_dns` | Map of security-domain name → membership DN | audits / downstream reference |
| `security_domain_role_dns` | Map of `"domain:role"` key → role DN | audits / downstream reference |

## 📚 Example Library

<details><summary><strong>1 · Minimal — a local user with secure defaults</strong></summary>

```hcl
module "local_user" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-local-user.git?ref=v1.0.0"

  local_user = {
    name = "jdoe"
  }
}
```

> 💡 The minimal call creates only the account: `annotation` is preserved as `orchestrator:terraform`, `pwd_update_required` defaults to `true` (a password change is forced at first login), and `security_domains` is empty — the account can authenticate but reaches nothing until access is explicitly granted.
</details>

<details><summary><strong>2 · Contact details and a display alias</strong></summary>

```hcl
module "local_user" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-local-user.git?ref=v1.0.0"

  local_user = {
    name       = "jdoe"
    first_name = "Jane"
    last_name  = "Doe"
    email      = "jane.doe@example.com"
    phone      = "+1-555-0100"
    name_alias = "Jane Doe (Network Ops)"
  }
}
```

> ℹ️ Use synthetic contact details in examples and version control — this module never requires real personal data to demonstrate its schema.
</details>

<details><summary><strong>3 · Setting an initial password (sensitive, out of band)</strong></summary>

```hcl
variable "svc_account_password" {
  type      = string
  sensitive = true
}

module "local_user" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-local-user.git?ref=v1.0.0"

  local_user = { name = "svc-terraform" }
  pwd        = var.svc_account_password
}
```

> 🔒 `pwd` is a separate `sensitive = true` variable, not a field on `local_user` — it is never logged, never emitted as an output, and should be supplied from a secrets manager or CI secret store, never committed to a `.tfvars` file.
</details>

<details><summary><strong>4 · Disabling an account without deleting it</strong></summary>

```hcl
module "local_user" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-local-user.git?ref=v1.0.0"

  local_user = {
    name           = "former-contractor"
    account_status = "inactive"
  }
}
```

> ℹ️ Setting `account_status = "inactive"` blocks login while preserving the account's audit history — prefer this to deletion for accounts under a retention obligation.
</details>

<details><summary><strong>5 · A time-boxed contractor account</strong></summary>

```hcl
module "local_user" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-local-user.git?ref=v1.0.0"

  local_user = {
    name       = "contractor-q3"
    expires    = true
    expiration = "2026-09-30 23:59:59"
  }
}
```

> ⚠️ `expiration` only takes effect when `expires = true` — this module validates that pairing at plan time. Use time-boxed accounts for contractors and temporary access grants.
</details>

<details><summary><strong>6 · Enforcing a per-user password lifetime</strong></summary>

```hcl
module "local_user" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-local-user.git?ref=v1.0.0"

  local_user = {
    name          = "svc-terraform"
    pwd_life_time = 90
  }
}
```

> ℹ️ `pwd_life_time` defaults to `0`, which defers to the fabric-wide password profile. Set an explicit value (in days, 0-3650) only when this account needs a lifetime that diverges from the fabric default.
</details>

<details><summary><strong>7 · Certificate-based authentication attribute</strong></summary>

```hcl
module "local_user" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-local-user.git?ref=v1.0.0"

  local_user = {
    name           = "svc-terraform"
    cert_attribute = "CN=svc-terraform,OU=automation"
  }
}
```

> ℹ️ `cert_attribute` supports X.509 certificate-based authentication as an alternative (or complement) to password authentication for automation accounts.
</details>

<details><summary><strong>8 · Enabling one-time-password (OTP) authentication</strong></summary>

```hcl
variable "svc_account_otp_seed" {
  type      = string
  sensitive = true
}

module "local_user" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-local-user.git?ref=v1.0.0"

  local_user = {
    name      = "jdoe"
    otpenable = true
  }
  otpkey = var.svc_account_otp_seed
}
```

> 🔒 `otpkey` is the OTP seed and is a separate sensitive variable, exactly like `pwd`. Provision it out of band; never commit a real seed to source control.
</details>

<details><summary><strong>9 · A single security-domain membership, read-only</strong></summary>

```hcl
module "local_user" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-local-user.git?ref=v1.0.0"

  local_user = { name = "auditor" }

  security_domains = {
    "prod-tenants" = {
      roles = {
        "read-all" = { priv_type = "readPriv" }
      }
    }
  }
}
```

> 💡 `priv_type` defaults to `readPriv` — the least-privilege role. This grants read-only access scoped to the `prod-tenants` security domain only.
</details>

<details><summary><strong>10 · A write-scoped operator across two security domains</strong></summary>

```hcl
module "local_user" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-local-user.git?ref=v1.0.0"

  local_user = { name = "netops-oncall" }

  security_domains = {
    "prod-tenants" = {
      roles = { "tenant-write" = { priv_type = "writePriv" } }
    }
    "shared-svcs" = {
      roles = { "tenant-write" = { priv_type = "writePriv" } }
    }
  }
}
```

> ⚠️ Each `security_domains` key must name an `aaaDomain` that already exists (see `terraform-aci-security-domain`) — an apply against a typo'd domain name fails against the live APIC, since this cannot be checked offline.
</details>

<details><summary><strong>11 · Multiple roles within one security domain</strong></summary>

```hcl
module "local_user" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-local-user.git?ref=v1.0.0"

  local_user = { name = "platform-admin" }

  security_domains = {
    "platform" = {
      roles = {
        "aaa"    = { priv_type = "writePriv" }
        "config" = { priv_type = "writePriv" }
        "ops"    = { priv_type = "readPriv" }
      }
    }
  }
}
```

> ℹ️ `roles` is a map keyed by role name within its security domain — add or remove roles independently without disturbing the others in the same domain.
</details>

<details><summary><strong>12 · Fabric-administrator membership (the reserved "all" domain)</strong></summary>

```hcl
module "local_user" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-local-user.git?ref=v1.0.0"

  local_user = { name = "fabric-admin" }

  security_domains = {
    "all" = {
      roles = { "aaa" = { priv_type = "writePriv" } }
    }
  }
}
```

> 🔒 The `"all"` domain name is reserved and grants access across every security domain in the fabric. Reserve it for genuine fabric administrators, not routine operator accounts.
</details>

<details><summary><strong>13 · A fully-specified local user (metadata + lifecycle + domains combined)</strong></summary>

```hcl
module "local_user" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-local-user.git?ref=v1.0.0"

  local_user = {
    name                = "jdoe"
    first_name          = "Jane"
    last_name           = "Doe"
    email               = "jane.doe@example.com"
    description         = "Network platform engineer"
    account_status      = "active"
    pwd_update_required = true
  }
  pwd = var.svc_account_password

  security_domains = {
    "prod-tenants" = {
      description = "Production tenant read/write"
      roles       = { "tenant-write" = { priv_type = "writePriv" } }
    }
  }
}
```

</details>

<details><summary><strong>14 · Many local users from one definition (caller-side for_each)</strong></summary>

```hcl
locals {
  operators = {
    "jdoe"  = { name = "jdoe", first_name = "Jane", last_name = "Doe" }
    "asmith" = { name = "asmith", first_name = "Alex", last_name = "Smith" }
  }
}

module "local_users" {
  source   = "git::https://github.com/microsoftexpert/terraform-aci-local-user.git?ref=v1.0.0"
  for_each = local.operators

  local_user = each.value
  security_domains = {
    "netops" = { roles = { "read-all" = { priv_type = "readPriv" } } }
  }
}

output "local_user_dns" {
  value = { for k, m in module.local_users : k => m.id }
}
```

> 💡 Instantiate the module with `for_each` at the caller level to onboard a team of operators from a single, auditable map — each with the same baseline security-domain grant.
</details>

<details><summary><strong>15 · 🏗️ End-to-end composition — security domain → local user → RBAC grant</strong></summary>

```hcl
provider "aci" {
  # configured + authenticated by the caller; insecure = false in production
}

# 1) A security domain to scope access — owned by terraform-aci-security-domain.
module "security_domain" {
  source          = "git::https://github.com/microsoftexpert/terraform-aci-security-domain.git?ref=v1.0.0"
  security_domain = { name = "prod-tenants", description = "Production tenant scope" }
}

# 2) This module: a local user with no default access, forced password rotation.
module "local_user" {
  source = "git::https://github.com/microsoftexpert/terraform-aci-local-user.git?ref=v1.0.0"

  local_user = {
    name        = "netops-oncall"
    description = "On-call network operations account"
  }
  pwd = var.netops_oncall_password

  # 3) Explicit, auditable RBAC grant into the domain provisioned above.
  security_domains = {
    (module.security_domain.name) = {
      roles = { "tenant-write" = { priv_type = "writePriv" } }
    }
  }
}

output "local_user_dn"          { value = module.local_user.id }
output "security_domain_dn"     { value = module.security_domain.id }
output "role_dns"               { value = module.local_user.security_domain_role_dns }
```

> 🏗️ One security domain in; a least-privilege local user out — the account exists with no access until this composition's explicit `security_domains` grant wires it into exactly the scope it needs, with the assignment fully visible in version control.
</details>

## 📥 Inputs

| Name | Type | Required | Default | Description |
|---|---|:--:|---|---|
| `local_user` | `object({...})` | ✅ | — | The local user: `name` (required, immutable) plus account lifecycle fields and the metadata tail. |
| `pwd` | `string` (sensitive) | ➖ | `null` | The account's system password. Omit to provision out of band. |
| `otpkey` | `string` (sensitive) | ➖ | `null` | The OTP seed key, used only when `local_user.otpenable = true`. |
| `security_domains` | `map(object({...}))` | ➖ | `{}` | Security-domain memberships and their RBAC roles, keyed by domain name. |

<details><summary><strong>Full input schema (from <code>variables.tf</code>)</strong></summary>

```hcl
variable "local_user" {
  type = object({
    name                = string                                     # REQUIRED, immutable (force-new), 1-64 chars
    account_status      = optional(string, "active")                 # active | inactive
    annotation          = optional(string, "orchestrator:terraform") # ACI annotation marker (kept identifiable)
    cert_attribute      = optional(string, null)                     # X.509 certificate attribute
    clear_pwd_history   = optional(bool, false)                      # trigger: clear password history
    description         = optional(string, null)                     # free-form description
    email               = optional(string, null)
    expiration          = optional(string, null)                     # "YYYY-MM-DD HH:MM:SS"; required if expires = true
    expires             = optional(bool, false)
    first_name          = optional(string, null)
    last_name           = optional(string, null)
    name_alias          = optional(string, null)                     # GUI display alias
    otpenable           = optional(bool, false)
    phone               = optional(string, null)
    pwd_life_time       = optional(number, 0)                        # days, 0-3650; 0 defers to the fabric-wide profile
    pwd_update_required = optional(bool, true)                       # secure default: force change at next login
    rbac_string         = optional(string, null)
    unix_user_id        = optional(string, null)
  })
  # validations: name length/charset; account_status enum; pwd_life_time range; expiration required when expires = true
}

variable "pwd" {
  type      = string
  default   = null
  sensitive = true
}

variable "otpkey" {
  type      = string
  default   = null
  sensitive = true
}

variable "security_domains" {
  type = map(object({
    annotation  = optional(string, "orchestrator:terraform")
    name_alias  = optional(string, null)
    description = optional(string, null)
    roles = optional(map(object({                      # keyed by role name
      priv_type   = optional(string, "readPriv")        # readPriv | writePriv
      annotation  = optional(string, "orchestrator:terraform")
      name_alias  = optional(string, null)
      description = optional(string, null)
    })), {})
  }))
  default = {}
  # validations: key length/charset for domains and roles; priv_type enum
}
```

</details>

## 🧾 Outputs

| Output | Description | Notes |
|---|---|---|
| `id` | Local user Distinguished Name (`uni/userext/user-{name}`) | Primary reference; fabric-scoped, not a parent DN for other modules. |
| `name` | Local user name | For composition / audit. |
| `security_domain_dns` | Map of security-domain name → membership DN | For downstream reference / audit. |
| `security_domain_role_dns` | Map of `"domain:role"` key → role DN | For downstream reference / audit. |

`pwd` and `otpkey` are never emitted as outputs.

## 🧠 Architecture Notes

- **Three resources, one keystone, two nesting levels.** `aci_local_user.this` is the keystone; `aci_user_security_domain.this` is `for_each` over `security_domains`; `aci_user_security_domain_role.this` is `for_each` over a **flattened** map built in a `locals` block, because roles are a grandchild (nested one level under each domain membership) — a single `for_each` cannot iterate a two-level structure directly.
- **Composite key for the flattened resource.** The flattening step builds `"${domain_key}:${role_key}"` keys so every role has a stable, order-independent address regardless of how many domains or roles precede it in the map.
- **No generic `parent_dn` on the children.** `aci_user_security_domain` links via `local_user_dn` and `aci_user_security_domain_role` links via `user_domain_dn` — both are the resource's own current (and only) parent-linking attribute, unlike modules where a legacy `tenant_dn`/`parent_dn` migration choice applies.
- **Secrets kept off the typed object.** `pwd` and `otpkey` are top-level `sensitive = true` variables, not fields inside `local_user` — this keeps the account's non-secret configuration freely readable in plan output while the two genuinely secret fields are marked and redacted independently.
- **Secure by omission.** The minimal call preserves `orchestrator:terraform`, creates zero security-domain memberships, and forces a password change at next login — nothing permissive is created by default, and reaching any tenant or fabric resource requires an explicit, reviewable `security_domains` entry.
- **Fabric-scoped, no parent DN.** Unlike tenant-scoped modules, this module takes no `*_dn` parent input — the local user lives directly under the fixed `uni/userext` container.

## 🧱 Design Principles

| Concern | Secure default | How to opt out (deliberately) |
|---|---|---|
| `security_domains` | `{}` — no security-domain membership; the account can authenticate but reaches nothing | Add explicit entries, scoped to the narrowest domain and `priv_type` the role actually needs. |
| `local_user.pwd_update_required` | `true` — forces a password change at next login (a deliberate deviation from the provider's own `"no"` default) | Set `false` only for automation accounts where an out-of-band rotation process already governs the credential. |
| `local_user.account_status` | `"active"` (matches the provider default) — but combined with the empty `security_domains` default, an active account still reaches nothing until access is explicitly granted | Set `"inactive"` to disable login without deleting the account (e.g. an offboarded contractor). |
| `pwd` / `otpkey` | `null` — unmanaged; provisioned out of band | Supply from a secrets manager or CI secret store at apply time; never commit to `.tfvars`. |
| `local_user.pwd_life_time` | `0` — defers to the fabric-wide password profile | Set an explicit 1-3650 day value only when this account needs to diverge from the fabric default. |
| `security_domains[*].roles[*].priv_type` | `readPriv` — read-only | Set `writePriv` explicitly for accounts that genuinely need to change configuration. |
| `local_user.annotation` | `orchestrator:terraform` — Terraform-managed objects stay identifiable in APIC | Extend the marker; do not blank it. |
| Transport (provider) | This suite instructs callers to set `insecure = false` with CA trust | The provider default is `insecure = true`; do not keep it as a steady state. |

## 🚀 Runbook

```bash
# From the module directory (offline, no credentials, no backend):
terraform init -backend=false
terraform validate
terraform fmt -check
```

- Pin the module by immutable tag: `?ref=v1.0.0` — never a branch.
- This module is plan-only from the library's perspective. A human runs `terraform plan` / `apply` against a sub-production APIC from their own pipeline, with a login scoped to the AAA privilege above. No cloud apply happens here.

## 🧪 Testing

The offline proof gate for this module:

- ✅ `terraform validate` — parses the module, resolves the `local_user` and `security_domains` object types, runs the name/enum/range/conditional validations, evaluates the `locals.domain_roles` flattening against declared defaults, and confirms every argument exists in the provider schema.
- ✅ `terraform fmt -check` — canonical formatting.
- ⛔ **Not exercised offline** (only a real `plan` / `apply` against an APIC covers these): whether a `security_domains` key names an `aaaDomain` that actually exists, APIC-side name-collision checks, password-complexity enforcement, and the computed DNs returned as `id` / `security_domain_dns` / `security_domain_role_dns`.

## 💬 Example Output

```text
$ terraform output
id                       = "uni/userext/user-netops-oncall"
name                     = "netops-oncall"
security_domain_dns = {
  "prod-tenants" = "uni/userext/user-netops-oncall/userdomain-prod-tenants"
}
security_domain_role_dns = {
  "prod-tenants:tenant-write" = "uni/userext/user-netops-oncall/userdomain-prod-tenants/role-tenant-write"
}
```

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `local_user.name must be 1-64 characters` | Name is empty or too long | Use a 1-64 character name. |
| `local_user.name may contain only letters, digits, and the characters _ . : -` | Name has spaces or unsupported characters | Remove spaces/special characters (ACI naming rules). |
| Changing `local_user.name` wants to destroy/recreate the account | `name` is immutable (force-new) | Treat a rename as a migration; expect the account and its security-domain grants to be replaced. |
| `local_user.expiration is required ... when local_user.expires is true` | `expires = true` set without `expiration` | Supply an `expiration` timestamp in `"YYYY-MM-DD HH:MM:SS"` format. |
| `... must be one of: readPriv, writePriv` | `priv_type` outside its closed enum | Use one of the two documented values. |
| New account can authenticate but every action is denied | `security_domains` is empty (the secure default) | Add an explicit `security_domains` entry with the domain and role the account actually needs. |
| Apply fails resolving a `security_domains` key | The named `aaaDomain` does not exist in APIC | Create the security domain first (see `terraform-aci-security-domain`), or correct the typo — this cannot be checked offline. |
| Password not visible after `terraform import` | `pwd` is never read back from APIC | Set `pwd` explicitly via `apply` if you need Terraform to manage it going forward. |
| `Post ... 401` / authentication error | Provider not configured or wrong credentials | Configure the `aci` provider with valid credentials and `url`; prefer signature auth for automation. |

## 🔗 Related Docs

- Cisco ACI provider — [`aci_local_user`](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs/resources/local_user)
- Cisco ACI provider — [`aci_user_security_domain`](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs/resources/user_security_domain)
- Cisco ACI provider — [`aci_user_security_domain_role`](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs/resources/user_security_domain_role)
- Cisco ACI provider — [provider configuration & authentication](https://registry.terraform.io/providers/CiscoDevNet/aci/latest/docs)
- Cisco APIC object model — classes `aaaUser` (local user), `aaaUserDomain` (security-domain membership), and `aaaUserRole` (RBAC role).
- Sibling modules: `terraform-aci-security-domain`, `terraform-aci-tacacs`, `terraform-aci-radius`, `terraform-aci-ldap`, `terraform-aci-saml`.
- This module's `SCOPE.md` — the cross-module contract.

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
