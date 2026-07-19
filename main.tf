# ── Keystone: the local user ────────────────────────────────────────────────────
# The local user (aaaUser) is a fabric-scoped AAA object; its id is the
# Distinguished Name uni/userext/user-{name}. It takes no parent DN input — it
# lives directly under the AAA security realm (uni/userext), not under a tenant.
# `name` is immutable — a change forces a new local user. Boolean-style knobs are
# surfaced as bool for ergonomics and rendered to the provider's "yes"/"no"
# strings; `pwd` and `otpkey` are accepted as separate sensitive variables so the
# `local_user` object itself never carries secret material.
resource "aci_local_user" "this" {
  name = var.local_user.name

  account_status      = var.local_user.account_status
  annotation          = var.local_user.annotation
  cert_attribute      = var.local_user.cert_attribute
  clear_pwd_history   = var.local_user.clear_pwd_history ? "yes" : "no"
  description         = var.local_user.description
  email               = var.local_user.email
  expiration          = var.local_user.expiration
  expires             = var.local_user.expires ? "yes" : "no"
  first_name          = var.local_user.first_name
  last_name           = var.local_user.last_name
  name_alias          = var.local_user.name_alias
  otpenable           = var.local_user.otpenable ? "yes" : "no"
  otpkey              = var.otpkey
  phone               = var.local_user.phone
  pwd                 = var.pwd
  pwd_life_time       = var.local_user.pwd_life_time
  pwd_update_required = var.local_user.pwd_update_required ? "yes" : "no"
  rbac_string         = var.local_user.rbac_string
  unix_user_id        = var.local_user.unix_user_id
}

# ── Children: security-domain memberships ────────────────────────────────────────
# One aci_user_security_domain (aaaUserDomain) per entry, iterated with for_each
# over a keyed map so inserts/removals never churn the whole set. Each domain
# membership is created under the local user via local_user_dn = the user's DN
# (this resource's own current parent-linking attribute — there is no separate
# parent_dn on aci_user_security_domain).
resource "aci_user_security_domain" "this" {
  for_each = var.security_domains

  local_user_dn = aci_local_user.this.id
  name          = each.key

  annotation  = each.value.annotation
  name_alias  = each.value.name_alias
  description = each.value.description
}

# Flatten security_domains[*].roles into a single map keyed by a stable composite
# "domain:role" key, so aci_user_security_domain_role — a grandchild of the local
# user, nested one level under each security domain — can be created with a
# single for_each over stable, order-independent keys.
locals {
  domain_roles = merge([
    for domain_key, domain in var.security_domains : {
      for role_key, role in domain.roles :
      "${domain_key}:${role_key}" => merge(role, {
        domain_key = domain_key
        role_key   = role_key
      })
    }
  ]...)
}

# ── Grandchildren: RBAC roles within each security-domain membership ────────────
# One aci_user_security_domain_role (aaaUserRole) per entry, iterated with
# for_each over the flattened map above. Each role is created under its security
# domain via user_domain_dn (this resource's own current parent-linking
# attribute — there is no separate parent_dn on aci_user_security_domain_role).
resource "aci_user_security_domain_role" "this" {
  for_each = local.domain_roles

  user_domain_dn = aci_user_security_domain.this[each.value.domain_key].id
  name           = each.value.role_key

  priv_type   = each.value.priv_type
  annotation  = each.value.annotation
  name_alias  = each.value.name_alias
  description = each.value.description
}
