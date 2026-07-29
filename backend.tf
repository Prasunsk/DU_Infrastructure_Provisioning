terraform {
  backend "http" {
    # address, lock_address, unlock_address are generated dynamically by provision.sh
    # and passed via -backend-config flags at terraform init time.
    # Credentials are injected via TF_HTTP_USERNAME and TF_HTTP_PASSWORD env vars.
    lock_method   = "PUT"
    unlock_method = "DELETE"
  }
}
