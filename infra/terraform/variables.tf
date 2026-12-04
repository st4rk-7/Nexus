variable "subscription_id" {
  description = "Azure subscription ID (az account show --query id -o tsv)"
  type        = string
}

variable "admin_cidrs" {
  description = "Networks allowed to SSH in and reach the Kubernetes API, e.g. [\"203.0.113.7/32\"] (curl -4 -s https://api.ipify.org)"
  type        = list(string)
}

variable "location" {
  description = "Azure region. The university's student policy only allows koreacentral, eastasia, malaysiawest, southafricanorth and indiasouthcentral."
  type        = string
  default     = "indiasouthcentral"
}

variable "vm_size" {
  description = "VM size. B2als_v2 (2 vCPU, 4 GB) runs the whole Nexus stack; 1 GB sizes are too small for MongoDB."
  type        = string
  default     = "Standard_B2als_v2"
}

variable "admin_username" {
  type    = string
  default = "nexus"
}

variable "ssh_public_key_path" {
  type    = string
  default = "~/.ssh/nexus_azure.pub"
}
