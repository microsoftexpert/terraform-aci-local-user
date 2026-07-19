variable "local_user" {
  description = <<-EOT
    The ACI local user to manage (resource aci_local_user, class aaaUser,
    DN uni/userext/user-{name}).

    A local user is a locally-authenticated APIC administrative account — a
    fabric-scoped object that lives directly under the AAA security realm
    (uni/userext), not under any tenant. The minimal call (only `name`) produces
    the safe object: the Terraform orchestrator annotation is preserved, no
    security-domain membership is granted (the account can authenticate but
    reaches nothing until `security_domains` is populated), and a password
    change is required at first use.

    object({
      name                = string                                     # REQUIRED. Local user name; immutable — a change forces replacement. 1-64 chars.
      account_status      = optional(string, "active")                 # active | inactive. Set "inactive" to disable login without deleting the account.
      annotation          = optional(string, "orchestrator:terraform") # ACI annotation marker; preserved so Terraform-managed objects are identifiable in APIC.
      cert_attribute      = optional(string, null)                     # X.509 certificate attribute used for certificate-based authentication.
      clear_pwd_history   = optional(bool, false)                      # Trigger: clear this user's password history. Resets to false once cleared.
      description         = optional(string, null)                     # Free-form description.
      email               = optional(string, null)                     # Contact email address.
      expiration          = optional(string, null)                     # Account expiration timestamp ("YYYY-MM-DD HH:MM:SS"). Required if expires = true.
      expires             = optional(bool, false)                      # Enable account expiration on the expiration timestamp above.
      first_name          = optional(string, null)                     # First name.
      last_name           = optional(string, null)                     # Last name.
      name_alias          = optional(string, null)                     # Display alias shown in the APIC GUI.
      otpenable           = optional(bool, false)                      # Enable one-time-password (TOTP) authentication for this user.
      phone               = optional(string, null)                     # Contact phone number.
      pwd_life_time       = optional(number, 0)                        # Per-user password lifetime override, in days (0-3650). 0 defers to the fabric-wide password profile.
      pwd_update_required = optional(bool, true)                       # Force a password change at next login. Secure default — deliberately stricter than the provider's own "no" default.
      rbac_string         = optional(string, null)                     # RBAC string (APIC-managed; rarely set directly).
      unix_user_id        = optional(string, null)                     # UNIX identifier for NFS/UNIX-style authentication integration.
    })
  EOT

  type = object({
    name                = string
    account_status      = optional(string, "active")
    annotation          = optional(string, "orchestrator:terraform")
    cert_attribute      = optional(string, null)
    clear_pwd_history   = optional(bool, false)
    description         = optional(string, null)
    email               = optional(string, null)
    expiration          = optional(string, null)
    expires             = optional(bool, false)
    first_name          = optional(string, null)
    last_name           = optional(string, null)
    name_alias          = optional(string, null)
    otpenable           = optional(bool, false)
    phone               = optional(string, null)
    pwd_life_time       = optional(number, 0)
    pwd_update_required = optional(bool, true)
    rbac_string         = optional(string, null)
    unix_user_id        = optional(string, null)
  })

  validation {
    condition     = length(var.local_user.name) >= 1 && length(var.local_user.name) <= 64
    error_message = "local_user.name must be 1-64 characters (the ACI managed-object name limit)."
  }

  validation {
    condition     = can(regex("^[a-zA-Z0-9_.:-]+$", var.local_user.name))
    error_message = "local_user.name may contain only letters, digits, and the characters _ . : - (ACI naming rules; no spaces)."
  }

  validation {
    condition     = contains(["active", "inactive"], var.local_user.account_status)
    error_message = "local_user.account_status must be one of: active, inactive."
  }

  validation {
    condition     = var.local_user.pwd_life_time >= 0 && var.local_user.pwd_life_time <= 3650
    error_message = "local_user.pwd_life_time must be between 0 and 3650 days."
  }

  validation {
    condition     = !var.local_user.expires || var.local_user.expiration != null
    error_message = "local_user.expiration is required (format \"YYYY-MM-DD HH:MM:SS\") when local_user.expires is true."
  }
}

variable "pwd" {
  type        = string
  default     = null
  sensitive   = true
  description = <<-EOT
    The local user's system password. Sensitive — never logged or emitted as an
    output. Omit (the default, null) to leave the password unmanaged by this
    module and provisioned out of band (e.g. set once by an administrator, via
    certificate-based authentication instead, or injected at apply time from a
    secrets manager and never committed to a `.tfvars` file). If set, the
    provider does not read this value back on import — it can only be written,
    never round-tripped from state.
  EOT
}

variable "otpkey" {
  type        = string
  default     = null
  sensitive   = true
  description = <<-EOT
    The seed key for one-time-password (TOTP) authentication, used only when
    `local_user.otpenable` is true. Sensitive — never logged or emitted as an
    output. Omit (the default, null) to leave the provider's own default
    ("DISABLEDDISABLED", i.e. OTP not usable) in place; provision a real seed
    out of band rather than committing it to source control.
  EOT
}

variable "security_domains" {
  description = <<-EOT
    Security-domain memberships for this local user (resource
    aci_user_security_domain, class aaaUserDomain, DN
    uni/userext/user-{name}/userdomain-{name}), each optionally carrying one or
    more RBAC roles (resource aci_user_security_domain_role, class aaaUserRole,
    DN uni/userext/user-{name}/userdomain-{name}/role-{name}), as a map keyed
    by security-domain name. The special domain name "all" grants access
    across every security domain in the fabric — reserve it for fabric
    administrators. Empty (the default) grants this user membership in NO
    security domain: the account can authenticate but reaches nothing until a
    domain (and a role within it) is explicitly granted — the least-privilege
    posture for a freshly created account.

    map(object({
      annotation  = optional(string, "orchestrator:terraform") # ACI annotation marker.
      name_alias  = optional(string, null)                     # Display alias shown in the APIC GUI.
      description = optional(string, null)                     # Free-form description.
      roles = optional(map(object({                            # RBAC roles within this security domain, keyed by role name.
        priv_type   = optional(string, "readPriv")             # readPriv | writePriv. Read-only by default.
        annotation  = optional(string, "orchestrator:terraform")
        name_alias  = optional(string, null)
        description = optional(string, null)
      })), {})
    }))
  EOT

  type = map(object({
    annotation  = optional(string, "orchestrator:terraform")
    name_alias  = optional(string, null)
    description = optional(string, null)
    roles = optional(map(object({
      priv_type   = optional(string, "readPriv")
      annotation  = optional(string, "orchestrator:terraform")
      name_alias  = optional(string, null)
      description = optional(string, null)
    })), {})
  }))
  default = {}

  validation {
    condition = alltrue([
      for k, d in var.security_domains : length(k) >= 1 && length(k) <= 64 && can(regex("^[a-zA-Z0-9_.:-]+$", k))
    ])
    error_message = "Every security_domains key must be 1-64 characters and match ^[a-zA-Z0-9_.:-]+$ (ACI naming rules)."
  }

  validation {
    condition = alltrue([
      for k, d in var.security_domains : alltrue([
        for rk, r in d.roles : length(rk) >= 1 && length(rk) <= 64 && can(regex("^[a-zA-Z0-9_.:-]+$", rk))
      ])
    ])
    error_message = "Every security_domains[*].roles key must be 1-64 characters and match ^[a-zA-Z0-9_.:-]+$ (ACI naming rules)."
  }

  validation {
    condition = alltrue([
      for k, d in var.security_domains : alltrue([
        for rk, r in d.roles : contains(["readPriv", "writePriv"], r.priv_type)
      ])
    ])
    error_message = "Every security_domains[*].roles[*].priv_type must be one of: readPriv, writePriv."
  }
}
