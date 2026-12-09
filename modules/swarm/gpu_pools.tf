###############################################################################
# terraform-azure-aisia/modules/swarm — workers GPU Swarm (VM Azure).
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
  # Substrat Swarm : MI300X exclu (accès GPU AMD aux services Swarm non vérifié) — utiliser le substrat AKS.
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
  }
}

locals {
  gpu_pools = {
    for name, p in var.gpu_pools : name => merge(p, {
      profile       = "${p.gpu_class}-x${p.gpu_count}"
      spec          = lookup(local.gpu_catalog, "${p.gpu_class}-x${p.gpu_count}", null)
      instance_type = try(local.gpu_catalog["${p.gpu_class}-x${p.gpu_count}"].instance_type, "unsupported-${p.gpu_class}-x${p.gpu_count}")
      vendor        = try(local.gpu_catalog["${p.gpu_class}-x${p.gpu_count}"].vendor, "nvidia")
    })
  }

  # Pool dont le profil est exporté (AISIA_HARDWARE_PROFILE).
  gpu_primary_pool = var.primary_gpu_pool != "" ? var.primary_gpu_pool : (length(local.gpu_pools) > 0 ? sort(keys(local.gpu_pools))[0] : "")

  aisia_hardware_profile = local.gpu_primary_pool != "" ? try(local.gpu_pools[local.gpu_primary_pool].profile, "") : ""

  # Profils offerts par ce fournisseur (message d'erreur lisible).
  gpu_profiles_available = join(", ", sort(keys(local.gpu_catalog)))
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


locals {
  # Un worker par (pool, indice) : hostname stable utilisé par cloud-init et par
  # la commande `docker node update`.
  gpu_nodes = merge([
    for pn, p in local.gpu_pools : {
      for i in range(p.node_count) : "${pn}-${i + 1}" => {
        pool          = pn
        hostname      = "${var.cluster_name}-gpu-${pn}-${i + 1}"
        profile       = p.profile
        gpu_class     = p.gpu_class
        gpu_count     = p.gpu_count
        vendor        = p.vendor
        spec          = p.spec
        instance_type = p.instance_type
        disk_gb       = p.model_disk_gb + 100
        spot          = false
      }
    }
  ]...)
}

locals {
  gpu_bootstrap = {
    for k, n in local.gpu_nodes : k => templatefile("${path.module}/templates/gpu-bootstrap.sh.tftpl", {
      admin_user  = var.admin_username
      gpu_class   = n.gpu_class
      gpu_count   = n.gpu_count
      profile     = n.profile
      model_dir   = "/var/lib/aisia/models"
      driver_step = "# Image Azure Ubuntu-HPC (microsoft-dsvm) : pilote NVIDIA, CUDA et NCCL préinstallés, rien à faire."
    })
  }
}

resource "azurerm_public_ip" "gpu_worker" {
  for_each            = local.gpu_nodes
  name                = "${each.value.hostname}-pip"
  location            = azurerm_resource_group.aisia.location
  resource_group_name = azurerm_resource_group.aisia.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = { Project = "AISIA" }
}

resource "azurerm_network_interface" "gpu_worker" {
  for_each            = local.gpu_nodes
  name                = "${each.value.hostname}-nic"
  location            = azurerm_resource_group.aisia.location
  resource_group_name = azurerm_resource_group.aisia.name

  ip_configuration {
    name                          = "ipcfg"
    subnet_id                     = azurerm_subnet.aisia.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.gpu_worker[each.key].id
  }

  tags = { Project = "AISIA" }
}

resource "azurerm_linux_virtual_machine" "gpu_worker" {
  for_each              = local.gpu_nodes
  name                  = each.value.hostname
  location              = azurerm_resource_group.aisia.location
  resource_group_name   = azurerm_resource_group.aisia.name
  size                  = each.value.instance_type
  admin_username        = var.admin_username
  network_interface_ids = [azurerm_network_interface.gpu_worker[each.key].id]

  custom_data = base64encode(<<-EOT
    #cloud-config
    hostname: ${each.value.hostname}
    manage_etc_hosts: true
    write_files:
      - path: /usr/local/bin/aisia-gpu-bootstrap.sh
        permissions: "0755"
        encoding: b64
        content: ${base64encode(local.gpu_bootstrap[each.key])}
    runcmd:
      - [ /usr/local/bin/aisia-gpu-bootstrap.sh ]
  EOT
  )

  admin_ssh_key {
    username   = var.admin_username
    public_key = var.ssh_public_key
  }

  # Disque racine = OS (100 Gio) + disque local des modèles (model_disk_gb).
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
    disk_size_gb         = each.value.disk_gb
  }

  # Image Ubuntu-HPC publiée par Microsoft : pilotes NVIDIA préinstallés, VM de génération 2.
  # https://learn.microsoft.com/en-us/azure/virtual-machines/azure-hpc-vm-images
  source_image_reference {
    publisher = "microsoft-dsvm"
    offer     = "ubuntu-hpc"
    sku       = "2204"
    version   = "latest"
  }

  depends_on = [azurerm_linux_virtual_machine.manager, terraform_data.gpu_pool_guard, terraform_data.gpu_primary_guard]

  tags = {
    Role                   = "swarm-gpu-worker"
    Project                = "AISIA"
    aisia_hardware_profile = each.value.profile
  }
}
