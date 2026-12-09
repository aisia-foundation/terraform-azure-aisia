###############################################################################
# terraform-azure-aisia — node pools GPU (AKS).
#
# Pools de nœuds GPU optionnels pour exécuter localement les modèles à poids
# ouverts (Ollama, vLLM) — AISIA v6.14.50. Désactivé par défaut : `gpu_pools = {}`
# ne crée aucune ressource.
#
# Catalogue : types d'instance officiels, vérifiés sur la documentation du
# fournisseur le 2026-12-04. Une classe absente chez ce fournisseur est listée dans
# le README ; aucun type non vérifié n'est proposé. Aucun prix n'est stocké ici :
# la sortie `gpu_pricing_urls` renvoie vers la page de prix officielle.
###############################################################################

locals {
  # Source : pages de séries de tailles Azure (liens doc_url), relues le 2026-12-04.
  #   NC A100 v4     1× NC24ads · 2× NC48ads · 4× NC96ads (A100 PCIe 80 Go)
  #   ND A100 v4     8× A100 40 Go (ND96asr_v4) · NDm A100 v4 : 8× A100 80 Go (ND96amsr_A100_v4)
  #   NCads H100 v5  1× NC40ads · 2× NC80adis (H100 NVL, 94 Go par GPU)
  #   ND H100 v5     8× H100 80 Go (ND96isr_H100_v5)
  #   ND H200 v5     8× H200 (ND96isr_H200_v5)
  #   ND MI300X v5   8× MI300X (ND96isr_MI300X_v5, AMD/ROCm)
  # Absent chez Azure dans cette famille : L4, A10G (NVadsA10_v5 = A10 fractionné, non retenu), L40S.
  gpu_catalog = {
    "a100-40g-x8" = {
      instance_type = "Standard_ND96asr_v4"
      gpu_count     = 8
      vendor        = "nvidia"
      vram_gb       = 40
      requires_spot = false
      doc_url       = "https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/ndasra100v4-series"
      pricing_url   = "https://azure.microsoft.com/en-us/pricing/details/virtual-machines/linux/"
    }
    "a100-80g-x1" = {
      instance_type = "Standard_NC24ads_A100_v4"
      gpu_count     = 1
      vendor        = "nvidia"
      vram_gb       = 80
      requires_spot = false
      doc_url       = "https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/nca100v4-series"
      pricing_url   = "https://azure.microsoft.com/en-us/pricing/details/virtual-machines/linux/"
    }
    "a100-80g-x2" = {
      instance_type = "Standard_NC48ads_A100_v4"
      gpu_count     = 2
      vendor        = "nvidia"
      vram_gb       = 80
      requires_spot = false
      doc_url       = "https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/nca100v4-series"
      pricing_url   = "https://azure.microsoft.com/en-us/pricing/details/virtual-machines/linux/"
    }
    "a100-80g-x4" = {
      instance_type = "Standard_NC96ads_A100_v4"
      gpu_count     = 4
      vendor        = "nvidia"
      vram_gb       = 80
      requires_spot = false
      doc_url       = "https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/nca100v4-series"
      pricing_url   = "https://azure.microsoft.com/en-us/pricing/details/virtual-machines/linux/"
    }
    "a100-80g-x8" = {
      instance_type = "Standard_ND96amsr_A100_v4"
      gpu_count     = 8
      vendor        = "nvidia"
      vram_gb       = 80
      requires_spot = false
      doc_url       = "https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/ndma100v4-series"
      pricing_url   = "https://azure.microsoft.com/en-us/pricing/details/virtual-machines/linux/"
    }
    "h100-x1" = {
      instance_type = "Standard_NC40ads_H100_v5"
      gpu_count     = 1
      vendor        = "nvidia"
      vram_gb       = 94
      requires_spot = false
      doc_url       = "https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/ncadsh100v5-series"
      pricing_url   = "https://azure.microsoft.com/en-us/pricing/details/virtual-machines/linux/"
    }
    "h100-x2" = {
      instance_type = "Standard_NC80adis_H100_v5"
      gpu_count     = 2
      vendor        = "nvidia"
      vram_gb       = 94
      requires_spot = false
      doc_url       = "https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/ncadsh100v5-series"
      pricing_url   = "https://azure.microsoft.com/en-us/pricing/details/virtual-machines/linux/"
    }
    "h100-x8" = {
      instance_type = "Standard_ND96isr_H100_v5"
      gpu_count     = 8
      vendor        = "nvidia"
      vram_gb       = 80
      requires_spot = false
      doc_url       = "https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/ndh100v5-series"
      pricing_url   = "https://azure.microsoft.com/en-us/pricing/details/virtual-machines/linux/"
    }
    "h200-x8" = {
      instance_type = "Standard_ND96isr_H200_v5"
      gpu_count     = 8
      vendor        = "nvidia"
      vram_gb       = 141
      requires_spot = false
      doc_url       = "https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/nd-h200-v5-series"
      pricing_url   = "https://azure.microsoft.com/en-us/pricing/details/virtual-machines/linux/"
    }
    "mi300x-x8" = {
      instance_type = "Standard_ND96isr_MI300X_v5"
      gpu_count     = 8
      vendor        = "amd"
      vram_gb       = 192
      requires_spot = false
      doc_url       = "https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/ndmi300xv5-series"
      pricing_url   = "https://azure.microsoft.com/en-us/pricing/details/virtual-machines/linux/"
    }
  }
}

locals {
  gpu_pools = {
    for name, p in var.gpu_pools : name => merge(p, {
      profile       = "${p.gpu_class}-x${p.gpu_count}"
      spec          = lookup(local.gpu_catalog, "${p.gpu_class}-x${p.gpu_count}", null)
      instance_type = try(local.gpu_catalog["${p.gpu_class}-x${p.gpu_count}"].instance_type, "unsupported-${p.gpu_class}-x${p.gpu_count}")
      vendor        = try(local.gpu_catalog["${p.gpu_class}-x${p.gpu_count}"].vendor, "nvidia")
      max_nodes     = coalesce(p.max_nodes, max(p.node_count, 1))
    })
  }

  # Pool dont le profil est exporté (AISIA_HARDWARE_PROFILE).
  gpu_primary_pool = var.primary_gpu_pool != "" ? var.primary_gpu_pool : (length(local.gpu_pools) > 0 ? sort(keys(local.gpu_pools))[0] : "")

  aisia_hardware_profile = local.gpu_primary_pool != "" ? try(local.gpu_pools[local.gpu_primary_pool].profile, "") : ""

  # Profils offerts par ce fournisseur (message d'erreur lisible).
  gpu_profiles_available = join(", ", sort(keys(local.gpu_catalog)))
}

locals {
  # Labels de nœud : le placement des services Ollama et vLLM d'AISIA cible
  # `aisia_ollama_cloud` / `aisia_vllm` ; le profil est lisible par `aisia_hardware_profile`.
  gpu_node_labels = {
    for name, p in local.gpu_pools : name => {
      aisia_pool             = "gpu"
      aisia_gpu              = "yes"
      aisia_gpu_class        = p.gpu_class
      aisia_gpu_count        = tostring(p.gpu_count)
      aisia_gpu_vendor       = p.vendor
      aisia_hardware_profile = p.profile
      aisia_ollama_cloud     = "yes"
      aisia_vllm             = "yes"
    }
  }
}

# Garde : refuse au plan une classe/combinaison absente du catalogue du fournisseur,
# plutôt que de laisser le fournisseur échouer à l'apply.
resource "terraform_data" "gpu_pool_guard" {
  for_each = local.gpu_pools
  input    = each.value.profile

  lifecycle {
    precondition {
      condition     = each.value.spec != null
      error_message = "Pool ${each.key} : le profil ${each.value.profile} n'existe pas chez ce fournisseur. Profils offerts : ${local.gpu_profiles_available}."
    }

    precondition {
      condition     = !try(each.value.spec.requires_spot, false) || each.value.spot
      error_message = "Le profil ${each.value.profile} n'est proposé par le fournisseur qu'en capacité préemptible/flex : positionner spot = true sur le pool ${each.key}."
    }
  }
}

resource "terraform_data" "gpu_primary_guard" {
  count = var.primary_gpu_pool != "" ? 1 : 0
  input = var.primary_gpu_pool

  lifecycle {
    precondition {
      condition     = contains(keys(var.gpu_pools), var.primary_gpu_pool)
      error_message = "primary_gpu_pool = ${var.primary_gpu_pool} n'est pas un pool déclaré dans gpu_pools."
    }
  }
}

resource "azurerm_kubernetes_cluster_node_pool" "gpu_pool" {
  for_each = local.gpu_pools

  # Nom de pool AKS : minuscules/chiffres, 12 caractères maximum.
  name                  = substr(replace(each.key, "-", ""), 0, 12)
  kubernetes_cluster_id = azurerm_kubernetes_cluster.aks.id
  vm_size               = each.value.instance_type
  os_sku                = each.value.vendor == "amd" ? "Ubuntu2204" : null

  # Autoscaler intégré d'AKS : min_count = 0 permet la mise à l'échelle à zéro.
  auto_scaling_enabled = true
  node_count           = each.value.node_count
  min_count            = each.value.min_nodes
  max_count            = each.value.max_nodes

  # Disque racine = OS (100 Gio) + disque local des modèles (model_disk_gb).
  os_disk_size_gb = each.value.model_disk_gb + 100
  os_disk_type    = "Managed"

  priority        = each.value.spot ? "Spot" : "Regular"
  eviction_policy = each.value.spot ? "Delete" : null
  spot_max_price  = each.value.spot ? -1 : null

  node_labels = merge(local.gpu_node_labels[each.key], { aisia_org = var.org_id })
  node_taints = [each.value.vendor == "amd" ? "amd.com/gpu=present:NoSchedule" : "nvidia.com/gpu=present:NoSchedule"]

  upgrade_settings {
    max_surge = "10%"
  }

  tags = merge(local.tags, { aisia_hardware_profile = each.value.profile })

  depends_on = [terraform_data.gpu_pool_guard, terraform_data.gpu_primary_guard]

  lifecycle {
    # L'autoscaler pilote node_count après la création.
    ignore_changes = [node_count]
  }
}
