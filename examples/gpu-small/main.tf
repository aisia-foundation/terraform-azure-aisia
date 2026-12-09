###############################################################################
# Exemple GPU « small » — terraform-azure-aisia (substrat AKS)
#
# Prérequis : credentials Azure.
#   az login
#   export ARM_SUBSCRIPTION_ID=<subscription-id>
#   export ARM_TENANT_ID=<tenant-id>
###############################################################################

terraform {
  required_version = ">= 1.5"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}
}

###############################################################################
# L1 — substrat AKS (1 nœud système, profil S)
###############################################################################
module "aisia_aks" {
  # Registre HCP privé (nécessite credentials) :
  #   source  = "aisia-foundation/aisia/azure"
  #   version = "6.14.50"
  source = "../../"

  org_id      = "acme"
  service_key = "C1"
  image_tag   = "v6.14.50"
  tier        = "saas"

  location       = "francecentral"
  resource_group = "aisia-acme-rg"
  cluster_name   = "aisia-acme-aks"
  node_count     = 1
  vm_size        = "Standard_D2s_v3"

  # API server privée par défaut : le L2 (provider kubernetes) doit tourner
  # depuis le VNet, un VPN ou un bastion. Pour une API publique restreinte :
  # private_cluster_enabled         = false
  # api_server_authorized_ip_ranges = ["203.0.113.10/32"] # IP d'administration
  # GPU optionnel (AISIA v6.14.50) : 1× A100 80 Go (Standard_NC24ads_A100_v4) — Azure n'offre pas de L4.
  # gpu_pools = {} (défaut) ne crée aucun GPU.
  gpu_pools = {
    local-models = {
      gpu_class     = "a100-80g"
      gpu_count     = 1
      node_count    = 1
      min_nodes     = 0 # mise à l'échelle à zéro quand aucun pod GPU n'est demandé
      max_nodes     = 2
      model_disk_gb = 1000 # disque LOCAL des modèles (jamais NFS)
    }
  }
}

###############################################################################
# L2 — déploiement AISIA (dans votre root module après cet example) :
#
# provider "kubernetes" {
#   host                   = module.aisia_aks.cluster_endpoint
#   client_certificate     = base64decode(module.aisia_aks.client_certificate)
#   client_key             = base64decode(module.aisia_aks.client_key)
#   cluster_ca_certificate = base64decode(module.aisia_aks.cluster_ca_certificate)
# }
#
# module "aisia_app" {
#   source  = "aisia-foundation/cluster/aisia"
#   version = "6.14.50"
#   image_tag = "v6.14.50"
#   tier      = "saas"
#   domain    = "acme.aisia.fr"
# }
###############################################################################

output "cluster_name" {
  value = module.aisia_aks.cluster_name
}

output "kubeconfig_command" {
  value = module.aisia_aks.kubeconfig_command
}

output "resource_group" {
  value = module.aisia_aks.resource_group_name
}

###############################################################################
# L2 GPU (dans votre root module après cet exemple) : profil matériel et
# placement Ollama/vLLM. `aisia_env` transmet AISIA_HARDWARE_PROFILE par extra_env ;
# OLLAMA_CLOUD_HOST, VLLM_CLOUD_URL et VLLM_CLOUD_MODEL sont posés par le module
# d'application (sorties ollama_cloud_url / vllm_cloud_url) quand l'image est renseignée.
#
# module "aisia_app" {
#   source    = "aisia-foundation/cluster/aisia"
#   extra_env = module.aisia_aks.aisia_env
#   ollama_cloud_image = "<image Ollama officielle, tag épinglé>"
#   vllm_cloud_image   = "<image vLLM officielle, tag épinglé>"
#   vllm_cloud_model   = "<modèle à poids ouverts>"
#   gpu_count_per_pod  = 1
# }
###############################################################################

output "aisia_env" {
  description = "À passer à la stack AISIA via extra_env : AISIA_HARDWARE_PROFILE."
  value       = module.aisia_aks.aisia_env
}

output "gpu_pricing_urls" {
  description = "Pages de prix officielles du fournisseur (aucun montant dans le module)."
  value       = module.aisia_aks.gpu_pricing_urls
}
