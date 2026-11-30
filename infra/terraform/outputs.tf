output "public_ip" {
  value = azurerm_public_ip.nexus.ip_address
}

output "ssh_command" {
  value = "ssh -i ~/.ssh/nexus_azure ${var.admin_username}@${azurerm_public_ip.nexus.ip_address}"
}

output "dashboard_url" {
  value = "http://${azurerm_public_ip.nexus.ip_address}:8081"
}
