output "id" {
  description = <<-EOT
    Distinguished Name (DN) of the local user — uni/userext/user-{name}. This is
    the primary cross-module reference. It is a fabric-scoped identity, not
    tenant-scoped, so it is typically consumed by audit tooling or by a
    caller-side lookup rather than passed as a parent DN to another module.
  EOT
  value       = aci_local_user.this.id
}

output "name" {
  description = "The local user name (aaaUser.name)."
  value       = aci_local_user.this.name
}

output "security_domain_dns" {
  description = "Map of security-domain name => security-domain membership DN (aaaUserDomain) for every managed domain."
  value       = { for k, d in aci_user_security_domain.this : k => d.id }
}

output "security_domain_role_dns" {
  description = "Map of \"domain:role\" key => RBAC role DN (aaaUserRole) for every managed role."
  value       = { for k, r in aci_user_security_domain_role.this : k => r.id }
}
