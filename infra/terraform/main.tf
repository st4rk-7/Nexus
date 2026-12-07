# Azure VM for Nexus: one Ubuntu server with a public IP, reachable by SSH key
# and serving the Nexus dashboard on port 8081.

terraform {
  required_version = ">= 1.5"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }

  # State lives in Azure Storage so the laptop and lab PC share it (and Azure locks it
  # during a run). Its resource group is separate, so `terraform destroy` never deletes it.
  backend "azurerm" {
    resource_group_name  = "nexus-tfstate-rg"
    storage_account_name = "nexustfst4rk77"
    container_name       = "tfstate"
    key                  = "nexus.tfstate"
  }
}

provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
}

resource "azurerm_resource_group" "nexus" {
  name     = "nexus-rg"
  location = var.location
}

resource "azurerm_virtual_network" "nexus" {
  name                = "nexus-vnet"
  address_space       = ["10.0.0.0/16"]
  location            = azurerm_resource_group.nexus.location
  resource_group_name = azurerm_resource_group.nexus.name
}

resource "azurerm_subnet" "nexus" {
  name                 = "nexus-subnet"
  resource_group_name  = azurerm_resource_group.nexus.name
  virtual_network_name = azurerm_virtual_network.nexus.name
  address_prefixes     = ["10.0.1.0/24"]
}

resource "azurerm_public_ip" "nexus" {
  name                = "nexus-ip"
  location            = azurerm_resource_group.nexus.location
  resource_group_name = azurerm_resource_group.nexus.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

# Firewall: SSH and the Kubernetes API only from admin networks (laptop, lab PC),
# the dashboard from anywhere. The backend and MongoDB stay closed to the internet.
resource "azurerm_network_security_group" "nexus" {
  name                = "nexus-nsg"
  location            = azurerm_resource_group.nexus.location
  resource_group_name = azurerm_resource_group.nexus.name

  security_rule {
    name                       = "ssh"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefixes    = var.admin_cidrs
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "kubernetes-api"
    priority                   = 105
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "6443"
    source_address_prefixes    = var.admin_cidrs
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "dashboard"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "8081"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  # Port 80 for Cloudflare, which proxies nexus.st4rk.me to the origin over plain HTTP.
  security_rule {
    name                       = "http"
    priority                   = 120
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_network_interface" "nexus" {
  name                = "nexus-nic"
  location            = azurerm_resource_group.nexus.location
  resource_group_name = azurerm_resource_group.nexus.name

  ip_configuration {
    name                          = "primary"
    subnet_id                     = azurerm_subnet.nexus.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.nexus.id
  }
}

resource "azurerm_network_interface_security_group_association" "nexus" {
  network_interface_id      = azurerm_network_interface.nexus.id
  network_security_group_id = azurerm_network_security_group.nexus.id
}

resource "azurerm_linux_virtual_machine" "nexus" {
  name                  = "nexus-vm"
  location              = azurerm_resource_group.nexus.location
  resource_group_name   = azurerm_resource_group.nexus.name
  size                  = var.vm_size
  admin_username        = var.admin_username
  network_interface_ids = [azurerm_network_interface.nexus.id]

  # First boot installs k3s (lightweight Kubernetes). The public IP goes into the API
  # certificate so kubectl works from outside; Traefik is off as Nexus brings its own Nginx.
  custom_data = base64encode(<<-EOT
    #!/bin/sh
    curl -sfL https://get.k3s.io | INSTALL_K3S_EXEC="--disable traefik --tls-san ${azurerm_public_ip.nexus.ip_address} --write-kubeconfig-mode 644" sh -
  EOT
  )

  # Key-only login; password SSH stays disabled.
  admin_ssh_key {
    username   = var.admin_username
    public_key = file(pathexpand(var.ssh_public_key_path))
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
}
