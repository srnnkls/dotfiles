packer {
  required_plugins {
    tart = {
      source  = "github.com/cirruslabs/tart"
      version = ">= 1.21.0"
    }
  }
}

variable "ssh_public_key" {
  type = string
}

source "tart-cli" "tahoe" {
  vm_base_name       = "ghcr.io/cirruslabs/macos-tahoe-vanilla:latest"
  vm_name            = "tahoe"
  cpu_count          = 4
  memory_gb          = 5
  disk_size_gb       = 120
  recovery_partition = "delete"
  headless           = true
  ssh_username       = "admin"
  ssh_password       = "admin"
  ssh_timeout        = "180s"
}

build {
  sources = ["source.tart-cli.tahoe"]

  provisioner "shell" {
    inline = [
      "install -d -m 700 ~/.ssh",
      "echo '${var.ssh_public_key}' > ~/.ssh/authorized_keys",
      "chmod 600 ~/.ssh/authorized_keys",
      "printf 'PasswordAuthentication no\\nKbdInteractiveAuthentication no\\n' | sudo tee /etc/ssh/sshd_config.d/100-key-only.conf >/dev/null",
      "sudo dscl . -passwd /Users/admin \"$(openssl rand -base64 24)\"",
    ]
  }
}
