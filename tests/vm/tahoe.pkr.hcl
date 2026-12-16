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
  vm_base_name       = "ghcr.io/cirruslabs/macos-tahoe-vanilla@sha256:eeec54bfe1f076e27786c5d92b89187a05b1d109b5071eb2dcdf02d596e34640"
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
      "pw=\"$(openssl rand -base64 24)\"",
      "dscl . -passwd /Users/admin '${build.Password}' \"$pw\"",
      # Automatic login reads the password from /etc/kcpassword, XORed with loginwindow's fixed key.
      "perl -e '@k=(0x7D,0x89,0x52,0x23,0xD2,0xBC,0xDD,0xEA,0xA3,0xB9,0x1F); $p=shift.\"\\0\"; $p.=\"\\0\" x ((12-length($p)%12)%12); print map { chr(ord(substr($p,$_,1)) ^ $k[$_ % 11]) } 0..length($p)-1' \"$pw\" | sudo tee /etc/kcpassword >/dev/null",
      "sudo chmod 600 /etc/kcpassword",
    ]
  }
}
