###############################################################################
# AISIA Terraform Azure — variables
#
# Contrat NORMALISÉ v6.14.1 : les 13 variables communes ci-dessous sont
# identiques (noms + types + defaults cloud-agnostiques) à tous les clouds ×
# substrats (référence : infra/terraform/gcp/{k8s,swarm}). Les defaults
# spécifiques au cloud (region, instance_flavor, substrate) sont adaptés à Azure.
# Le worker T7 (app/deploy) génère ces variables via CloudProvider._tfvars.
###############################################################################

# ── Contrat normalisé (commun à tous les clouds) ───────────────────────────
variable "org_id" {
  description = "Identifiant de l'organisation AISIA (tenant)."
  type        = string
}

variable "service_key" {
  description = "Brique déployée (C1..C11, cf. aisia_deployable_services)."
  type        = string
}

variable "runtime_kind" {
  description = "edge|compute|compute-gpu|data|ops|security."
  type        = string
  default     = "compute"
}

variable "substrate" {
  description = "Substrat cible (k8s|swarm). Ici : swarm."
  type        = string
  default     = "swarm"
}

variable "profile" {
  description = "Profil de dimensionnement (S|M|L|XL)."
  type        = string
  default     = "S"
}

variable "region" {
  description = "Région Azure (préférer francecentral pour conformité RGPD)."
  type        = string
  default     = "francecentral"
}

variable "node_count" {
  description = "Nombre de nœuds workers (le manager est en plus)."
  type        = number
  default     = 1
}

variable "instance_flavor" {
  description = "Taille VM Azure des nœuds (Standard_D2s_v3 = 2 vCPU / 8 GB RAM)."
  type        = string
  default     = "Standard_D2s_v3"
}

variable "image_registry" {
  description = "Registry des images AISIA."
  type        = string
  default     = "registry.aisia.fr"
}

variable "image_tag" {
  description = "Tag d'image AISIA à déployer."
  type        = string
  default     = "v6.14.50"
}

variable "domain" {
  description = "Domaine custom de l'org (vide = *.aisia.fr)."
  type        = string
  default     = ""
}

variable "tier" {
  description = "Offre (saas|baas|paas)."
  type        = string
  default     = "saas"
}

variable "gpu_enabled" {
  description = "Provisionner un pool GPU (runtime compute-gpu / inférence C4)."
  type        = bool
  default     = false
}

# ── Spécifiques Azure ──────────────────────────────────────────────────────
variable "subscription_id" {
  description = "ID de la souscription Azure cible."
  type        = string
}

variable "tenant_id" {
  description = "Tenant ID Azure AD."
  type        = string
}

variable "vnet_cidr" {
  description = "CIDR du VNet dédié (par défaut 10.43.0.0/16)."
  type        = string
  default     = "10.43.0.0/16"
}

variable "cluster_name" {
  description = "Nom logique du cluster (préfixe des ressources)."
  type        = string
  default     = "aisia-azure"
}

variable "admin_username" {
  description = "Nom de l'utilisateur admin SSH."
  type        = string
  default     = "aisia"
}

variable "ssh_public_key" {
  description = "Clé publique SSH (contenu OpenSSH du fichier id_rsa.pub)."
  type        = string
}

variable "ssh_allowed_cidrs" {
  description = "CIDRs optionnels autorisés à se connecter en SSH. Une liste vide désactive l'exposition SSH."
  type        = list(string)
  default     = []
  validation {
    condition = alltrue([
      for cidr in var.ssh_allowed_cidrs :
      cidr != "0.0.0.0/0" && can(cidrhost(cidr, 0))
    ])
    error_message = "ssh_allowed_cidrs ne peut contenir 0.0.0.0/0 et chaque valeur doit être un CIDR valide. Une liste vide désactive SSH."
  }
}

variable "web_ingress_cidrs" {
  description = "Sources autorisées en entrée HTTP/HTTPS (Traefik). Défaut [\"*\"] = public, fonction du substrat ; restreindre à des CIDR (CDN, WAF, réseau d'entreprise) pour durcir."
  type        = list(string)
  default     = ["*"]
  nullable    = false
  validation {
    condition = length(var.web_ingress_cidrs) > 0 && alltrue([
      for c in var.web_ingress_cidrs : c == "*" || can(cidrhost(c, 0))
    ]) && (length(var.web_ingress_cidrs) == 1 || !contains(var.web_ingress_cidrs, "*"))
    error_message = "web_ingress_cidrs : [\"*\"] ou une liste non vide de CIDR valides (« * » ne se combine pas avec d'autres valeurs)."
  }
}

###############################################################################
# GPU — pools de nœuds pour les modèles à poids ouverts (v6.14.50)
###############################################################################
# Pools de nœuds GPU dédiés aux modèles à poids ouverts (AISIA v6.14.50).
# Map « nom du pool => définition » ; vide par défaut = aucun GPU, aucun coût.
# Nom du pool : minuscules/chiffres/tirets, 12 caractères maximum, commence par une lettre.
#
# Champs :
# gpu_class     Classe de GPU : l4, a10g, l40s, a100-40g, a100-80g, h100, h200, mi300x.
# gpu_count     GPUs par nœud : 1, 2, 4 ou 8 (selon le catalogue du fournisseur ;
#               une combinaison absente est refusée au plan, avec la liste des profils offerts).
#     node_count    Nombre de workers GPU (défaut 1). 0 = pool déclaré mais sans nœud
#                   (mise à l'échelle à zéro manuelle : Swarm n'a pas d'autoscaling d'instances).
#     model_disk_gb Taille (GiB) du disque LOCAL des modèles, monté sur /var/lib/aisia/models
#                   (disque bloc rattaché au nœud, jamais NFS/NAS ; défaut 500).
#
# Le profil matériel résultant est « <gpu_class>-x<gpu_count> » (ex. h100-x8) : c'est la valeur
# exportée dans AISIA_HARDWARE_PROFILE (sortie aisia_env).
# Azure Swarm : NVIDIA uniquement (MI300X : substrat AKS). Le quota vCPU de la série doit être demandé par abonnement et région.
variable "gpu_pools" {
  description = "Pools de nœuds GPU optionnels pour exécuter localement les modèles à poids ouverts : map nom du pool vers définition (gpu_class, gpu_count, node_count, disque des modèles…). Vide = aucun GPU, aucun coût. Le profil <classe>-x<n> est exporté dans AISIA_HARDWARE_PROFILE."
  type = map(object({
    gpu_class     = string
    gpu_count     = optional(number, 1)
    node_count    = optional(number, 1)
    model_disk_gb = optional(number, 500)
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for k, _ in var.gpu_pools : can(regex("^[a-z][a-z0-9-]{0,11}$", k))])
    error_message = "gpu_pools : nom de pool en minuscules/chiffres/tirets, 12 caractères maximum, commençant par une lettre."
  }

  validation {
    condition     = alltrue([for p in values(var.gpu_pools) : contains(["l4", "a10g", "l40s", "a100-40g", "a100-80g", "h100", "h200", "mi300x"], p.gpu_class)])
    error_message = "gpu_pools[*].gpu_class doit valoir : l4, a10g, l40s, a100-40g, a100-80g, h100, h200, mi300x."
  }

  validation {
    condition     = alltrue([for p in values(var.gpu_pools) : contains([1, 2, 4, 8], p.gpu_count)])
    error_message = "gpu_pools[*].gpu_count doit valoir 1, 2, 4 ou 8."
  }

  validation {
    condition     = alltrue([for p in values(var.gpu_pools) : p.node_count >= 0 && p.model_disk_gb >= 100])
    error_message = "gpu_pools[*] : node_count >= 0 et model_disk_gb >= 100."
  }
}

variable "primary_gpu_pool" {
  description = "Pool dont le profil matériel est exporté dans AISIA_HARDWARE_PROFILE (sortie `aisia_env`). Vide = premier pool par ordre alphabétique."
  type        = string
  default     = ""
  nullable    = false
}
