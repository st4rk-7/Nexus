variable "subscription_id" {
  description = "Azure subscription ID (az account show --query id -o tsv)"
  type        = string
}

variable "admin_cidr" {
  description = "Network allowed to SSH in, e.g. your public IP as 203.0.113.7/32 (curl -s ifconfig.me)"
  type        = string
}

variable "location" {
  description = "Azure region. Student subscriptions only allow some regions."
  type        = string
  default     = "centralindia"
}

variable "vm_size" {
  description = "VM size. B2s (4 GB) runs the whole Nexus stack; B1s (1 GB) is too small for MongoDB."
  type        = string
  default     = "Standard_B2s"
}

variable "admin_username" {
  type    = string
  default = "nexus"
}

variable "ssh_public_key_path" {
  type    = string
  default = "~/.ssh/nexus_azure.pub"
}
