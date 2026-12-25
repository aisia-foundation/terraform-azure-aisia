<!-- GENERATED:09_publications:start -->
<!--
  GÉNÉRÉ — ne pas éditer à la main.
  Source: scripts/generate/09_publications.py
  Régénérer: python3 scripts/aisia.py regen
  Gate deploy: python3 scripts/release/deploy.py <ver> --mode docs
-->

# terraform-azure-aisia

> **v6.14.54** — module registry — bootstrap Azure + substrat AISIA

## Cœur d'AISIA (identité produit)

**AISIA** signifie **Artificial Intelligence Smart Integration Architecture**.

AISIA est le **chef d'orchestre IA local-first** en **SaaS, BaaS et PaaS** : une requête entre, le meilleur modèle (local ou cloud) exécute, la réponse sort traçable et gouvernée. Déploiement Terraform sur AWS, Azure, Google Cloud, OVH ou Scaleway — ou instance opérée.

**Fonction première** : orchestrer chaque requête IA en **local-first** (Ollama sur cluster)
puis cloud si nécessaire — via `BanditRouter`, pas un simple reverse-proxy.

**Différenciation** : orchestration local-first — pas un proxy LLM stateless, et pas un proxy d'adresses IP. Le nombre de modèles du tableau est un catalogue daté, pas le nombre de modèles utilisables.

| vs proxy LLM | AISIA |
|--------------|-------|
| 1 provider fixe | **174** moteurs IA |
| Catalogue modèles | **7551** modèles en référence (sans doublon, cloud et local) |
| Modèles locaux configurés (`enabled: true`) | **26** / 103 catalogués |
| Stateless | Qdrant + audit AI Act + multi-tenant |
| SaaS opaque | Déployable Swarm/K8s |

Documentation : [aisia.fr/docs](https://aisia.fr/docs)

Pages publiques : [passerelle IA](https://aisia.fr/passerelle-ia) ·
[proxy LLM](https://aisia.fr/proxy-llm) ·
[comparatif des passerelles](https://aisia.fr/comparatifs/passerelles-llm) ·
[alternative à OpenRouter](https://aisia.fr/alternatives/openrouter) ·
[Claude Code, Cursor, VS Code](https://aisia.fr/integrations/claude-code-cursor-vscode) ·
[produit](https://aisia.fr/produit) ·
[tarifs](https://aisia.fr/pricing) ·
[API](https://aisia.fr/docs/api) ·
[MCP](https://aisia.fr/mcp)

AISIA n'a pas d'organisation sur Hugging Face. Le monolithe produit n'est pas un dépôt public.

```mermaid
flowchart LR
  App[Application] --> AISIA[AISIA orchestration]
  AISIA --> Local[Ollama local]
  AISIA --> Cloud[Providers cloud]
```


---
<!-- GENERATED:09_publications:end -->

## Architecture

```
Azure Resource Group
  └─ AKS Cluster (SystemAssigned identity, CNI Azure, LB Standard)
       ├─ Node pool "system" (VirtualMachineScaleSets, Standard_D2s_v3 par défaut)
       └─ Node pool "gpu" (Standard_NC4as_T4_v3, optionnel — gpu_enabled=true)
```

Région par défaut : `francecentral` (conformité RGPD).

## Usage

```hcl
provider "azurerm" {
  features {}
}

provider "kubernetes" {
  host                   = module.aisia_aks.cluster_endpoint
  client_certificate     = base64decode(module.aisia_aks.client_certificate)
  client_key             = base64decode(module.aisia_aks.client_key)
  cluster_ca_certificate = base64decode(module.aisia_aks.cluster_ca_certificate)
}

# L1 — substrat AKS
module "aisia_aks" {
  source  = "aisia-foundation/aisia/azure"
  version = "6.14.54"

  org_id      = "acme"
  service_key = "C1"
  image_tag   = "v6.14.54"

  location       = "francecentral"
  resource_group = "aisia-acme-rg"
  node_count     = 2

  # API privée par défaut. Pour piloter le L2 depuis l'extérieur du VNet :
  private_cluster_enabled         = false
  api_server_authorized_ip_ranges = ["203.0.113.10/32"] # IP d'administration
}

# L2 — déploiement AISIA sur AKS
module "aisia_app" {
  source  = "aisia-foundation/cluster/aisia"
  version = "6.14.54"

  image_tag = "v6.14.54"
  tier      = "saas"
  domain    = "acme.aisia.fr"
}
```

## Inputs

| Nom | Description | Type | Défaut | Requis |
|-----|-------------|------|--------|--------|
| `org_id` | Identifiant de l'organisation AISIA (tenant) | `string` | — | oui |
| `service_key` | Brique déployée (C1..C11) | `string` | — | oui |
| `runtime_kind` | edge \| compute \| compute-gpu \| data \| ops \| security | `string` | `"compute"` | non |
| `substrate` | Substrat cible (ce module = k8s) | `string` | `"k8s"` | non |
| `profile` | Profil de dimensionnement (S \| M \| L \| XL) | `string` | `"S"` | non |
| `node_count` | Nombre de nœuds du pool système AKS | `number` | `1` | non |
| `image_registry` | Registry des images AISIA | `string` | `"registry.aisia.fr"` | non |
| `image_tag` | Tag d'image AISIA (pour tagging Azure) | `string` | `"v6.14.54"` | non |
| `domain` | Domaine custom (vide = *.aisia.fr) | `string` | `""` | non |
| `tier` | Offre tarifaire (saas \| baas \| paas) | `string` | `"saas"` | non |
| `gpu_enabled` | Provisionner un node pool GPU (Standard_NC4as_T4_v3) | `bool` | `false` | non |
| `location` | Région Azure (francecentral = RGPD) | `string` | `"francecentral"` | non |
| `resource_group` | Nom du Resource Group Azure créé | `string` | `"aisia-aks-rg"` | non |
| `cluster_name` | Préfixe du cluster AKS | `string` | `"aisia-aks"` | non |
| `vm_size` | Taille VM nœuds AKS (Standard_D2s_v3 = 2 vCPU / 8 GB) | `string` | `"Standard_D2s_v3"` | non |
| `k8s_version` | Version Kubernetes AKS (null = recommandée Azure) | `string` | `null` | non |
| `gpu_vm_size` | Taille VM pool GPU optionnel | `string` | `"Standard_NC4as_T4_v3"` | non |
| `private_cluster_enabled` | API server privée ; `false` exige `api_server_authorized_ip_ranges` | `bool` | `true` | non |
| `api_server_authorized_ip_ranges` | Plages autorisées sur l'API publique (`0.0.0.0/0` refusé) | `list(string)` | `[]` | non |
| `network_policy` | Moteur NetworkPolicy (`azure` \| `calico`) | `string` | `"azure"` | non |
| `gpu_pools` | Pools de nœuds GPU optionnels pour les modèles à poids ouverts (voir § GPU) ; vide = aucun GPU | `map(object)` | `{}` | non |
| `primary_gpu_pool` | Pool dont le profil est exporté dans `AISIA_HARDWARE_PROFILE` (vide = premier par ordre alphabétique) | `string` | `""` | non |

## Outputs

| Nom | Description | Sensible |
|-----|-------------|----------|
| `cluster_name` | Nom du cluster AKS | non |
| `cluster_endpoint` | Endpoint control plane AKS (API server URL) | oui |
| `kube_config_raw` | Kubeconfig brut AKS | oui |
| `client_certificate` | Certificat client AKS (base64) | oui |
| `client_key` | Clé client AKS (base64) | oui |
| `cluster_ca_certificate` | CA certificate AKS (base64) | oui |
| `kubeconfig_command` | Commande `az aks get-credentials ...` | non |
| `resource_group_name` | Nom du Resource Group créé | non |
| `location` | Région Azure du déploiement | non |
| `gpu_pool_enabled` | Node pool GPU provisionné ? | non |
| `aisia_hardware_profile` | Profil matériel du pool principal (ex. `h100-x8`), valeur de `AISIA_HARDWARE_PROFILE` | non |
| `aisia_env` | Map d'environnement à passer en `extra_env` à la stack AISIA (`AISIA_HARDWARE_PROFILE`) | non |
| `gpu_pools` | Pools GPU déclarés : profil, type d'instance, GPUs, VRAM, nœuds, liens doc et prix | non |
| `gpu_pricing_urls` | Page de prix officielle du fournisseur par pool (aucun montant dans le module) | non |
| `gpu_model_store_path` | Chemin des modèles sur les nœuds GPU (disque local, jamais NFS) | non |

## GPU : modèles à poids ouverts en local (v6.14.50)

Le module sait provisionner des pools de nœuds GPU **optionnels** pour exécuter localement les modèles à poids ouverts d'AISIA (Ollama, vLLM), des plus petits aux plus grands (multi-GPU). `gpu_pools = {}` (défaut) ne crée **aucune** ressource GPU. Substrats couverts : AKS (racine) et `modules/swarm`. L'ancien couple `gpu_enabled` / `gpu_*` (pool unique) est conservé tel quel.

Catalogue des types d'instance, relu sur la documentation officielle du fournisseur le 2026-12-04. Une combinaison absente est **refusée au plan** avec la liste des profils offerts : aucun type non vérifié n'est proposé.

| GPU | GPUs par nœud | Profil AISIA | Type d'instance | Source |
|-----|---------------|--------------|-----------------|--------|
| NVIDIA A100 40 Go | 8 | `a100-40g-x8` | `Standard_ND96asr_v4` | [doc](https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/ndasra100v4-series) |
| NVIDIA A100 80 Go | 1 | `a100-80g-x1` | `Standard_NC24ads_A100_v4` | [doc](https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/nca100v4-series) |
| NVIDIA A100 80 Go | 2 | `a100-80g-x2` | `Standard_NC48ads_A100_v4` | [doc](https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/nca100v4-series) |
| NVIDIA A100 80 Go | 4 | `a100-80g-x4` | `Standard_NC96ads_A100_v4` | [doc](https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/nca100v4-series) |
| NVIDIA A100 80 Go | 8 | `a100-80g-x8` | `Standard_ND96amsr_A100_v4` | [doc](https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/ndma100v4-series) |
| NVIDIA H100 | 1 | `h100-x1` | `Standard_NC40ads_H100_v5` | [doc](https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/ncadsh100v5-series) |
| NVIDIA H100 | 2 | `h100-x2` | `Standard_NC80adis_H100_v5` | [doc](https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/ncadsh100v5-series) |
| NVIDIA H100 | 8 | `h100-x8` | `Standard_ND96isr_H100_v5` | [doc](https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/ndh100v5-series) |
| NVIDIA H200 | 8 | `h200-x8` | `Standard_ND96isr_H200_v5` | [doc](https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/nd-h200-v5-series) |
| AMD MI300X | 8 | `mi300x-x8` | `Standard_ND96isr_MI300X_v5` (K8s seulement) | [doc](https://learn.microsoft.com/en-us/azure/virtual-machines/sizes/gpu-accelerated/ndmi300xv5-series) |

**Classes absentes chez ce fournisseur :** L4, A10G, L40S : non retenus (la série NVadsA10_v5 propose un A10 fractionné, pas un A10G). MI300X : disponible sur AKS seulement (8 GPU) ; le substrat Swarm l'exclut (accès GPU AMD aux services Swarm non vérifié).

### Variables

| Variable | Rôle |
|----------|------|
| `gpu_pools` | Map `nom => { gpu_class, gpu_count, node_count, … }`. `gpu_class` : `l4`, `a10g`, `l40s`, `a100-40g`, `a100-80g`, `h100`, `h200`, `mi300x` ; `gpu_count` : 1, 2, 4 ou 8 ; `node_count` : nombre de nœuds ; `min_nodes` / `max_nodes` (K8s) : bornes de l'autoscaling, `min_nodes = 0` = mise à l'échelle à zéro ; `model_disk_gb` : disque local des modèles (défaut 500 Gio ; disque racine = 100 Gio d'OS + `model_disk_gb`) ; `spot` quand le fournisseur le permet. |
| `primary_gpu_pool` | Pool dont le profil est exporté dans `AISIA_HARDWARE_PROFILE` (défaut : premier pool par ordre alphabétique). |

Mise à l'échelle à zéro : AKS : autoscaler intégré, `min_nodes = 0` permet le zéro nœud. Swarm : `node_count = 0` = pool sans nœud (pas d'autoscaling d'instances).

### Pilotes, toolkit et runtime

AKS : pilotes NVIDIA installés par AKS sur les tailles GPU ; device plugin NVIDIA (ou GPU Operator) à installer dans le cluster ; MI300X : AMD GPU Operator (>= 1.2.1) avec ROCm 6.2.2, seule combinaison documentée par AMD pour AKS. Swarm : image Microsoft `ubuntu-hpc` 22.04 (pilote NVIDIA, CUDA et NCCL préinstallés), NVIDIA Container Toolkit par cloud-init.

### Placement et profil matériel

Le profil `<classe>-x<n>` (ex. `h100-x8`, `l4-x1`) est la valeur de **`AISIA_HARDWARE_PROFILE`**. La sortie `aisia_env` la fournit à la stack : `extra_env = module.<cluster>.aisia_env` sur `terraform-aisia-cluster` ou `terraform-aisia-swarm`.

Étiquettes posées sur les nœuds GPU (à cibler dans les contraintes de placement des services Ollama et vLLM) :

| Substrat | Étiquettes |
|----------|------------|
| Kubernetes | `aisia_pool=gpu`, `aisia_gpu=yes`, `aisia_gpu_class`, `aisia_gpu_count`, `aisia_gpu_vendor`, `aisia_hardware_profile`, `aisia_ollama_cloud=yes`, `aisia_vllm=yes` (clés avec soulignés) ; taint `nvidia.com/gpu=present:NoSchedule` (`amd.com/gpu` pour MI300X). |
| Swarm | Étiquettes **moteur** posées par cloud-init (`engine.labels.aisia.*`) ; étiquettes **de nœud** (`node.labels.aisia.gpu`, `aisia.gpu_class`, `aisia.gpu_count`, `aisia.gpu_vendor`, `aisia.hardware_profile`, `aisia.ollama_cloud=yes`, `aisia.vllm=yes`) à poser depuis un manager avec les commandes de la sortie `gpu_swarm_label_commands` après le join. |

### Stockage des modèles

Les modèles vivent sur le **disque local du nœud** (`/var/lib/aisia/models`, sortie `gpu_model_store_path`), jamais sur NFS/NAS : les datastores et les poids actifs restent sur disque local, conformément à la règle de localité du projet.

### Coût

Aucun prix n'est stocké dans ce module (il dépend de la région, du contrat et du moment). La sortie `gpu_pricing_urls` renvoie, par pool, la page de prix officielle : https://azure.microsoft.com/en-us/pricing/details/virtual-machines/linux/

### Exemples

- `examples/gpu-small` : 1× A100 80 Go (Azure n'a pas de L4) ;
- `examples/gpu-large` : 8× H100.

### Ce qu'un `validate` ne prouve pas

Quota GPU du compte, disponibilité du type dans la région/zone, pilote réellement chargé (`nvidia-smi -L` sur le nœud) et placement effectif des services. Quota vCPU par famille (NC A100 v4, ND A100 v4, NCads H100 v5, ND H100 v5, ND H200 v5, ND MI300X v5) à demander par abonnement et région ; ces séries sont soumises à restrictions d'accès.

## Prérequis

- OpenTofu >= 1.5 ou Terraform >= 1.5
- Provider `hashicorp/azurerm ~> 4.0`
- `az login` ou variables ARM_* d'environnement
- `provider "kubernetes"` configuré dans le root module avec les outputs sensibles
- Module `aisia-foundation/cluster/aisia`, à la même version que ce module (voir « Usage »), pour déployer l'application

## Sécurité par défaut

- **RBAC Kubernetes** explicitement activé.
- **API server privée** (`private_cluster_enabled = true`) : le provider
  `kubernetes` du L2 doit tourner depuis le VNet, un VPN ou un bastion. Pour une
  API publique, `private_cluster_enabled = false` **et** au moins une plage dans
  `api_server_authorized_ip_ranges` (précondition bloquante sinon).
- **NetworkPolicy** activée (`network_policy = "azure"`, ou `calico`).
- Sous-module `modules/swarm` : l'entrée web 80/443 reste publique par défaut
  (`web_ingress_cidrs = ["*"]`, fonction même du substrat ; exception trivy
  `AVD-AZU-0047` justifiée dans le code). **Durcir** avec les CIDR d'un CDN,
  d'un WAF ou du réseau d'entreprise. SSH et Swarm ne sont jamais publics.

> **Mise à niveau d'un cluster existant** — activer `private_cluster_enabled`
> sur un cluster AKS déjà créé le **recrée**. Pour le conserver, fixer
> `private_cluster_enabled = false` et renseigner
> `api_server_authorized_ip_ranges`. L'ajout d'une NetworkPolicy peut aussi
> exiger une recréation selon la version du provider : lire le `plan`.

## Licence

[Mozilla Public License 2.0](LICENSE) — Copyright (c) 2026 AISIA (Sébastien Lambert).

## Référence des variables & sorties (auto-générée)

<!-- BEGIN_TF_DOCS -->
### Inputs (parité `variables.tf`)

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `org_id` | `string` | `—` | Identifiant de l'organisation AISIA (tenant). |
| `service_key` | `string` | `—` | Brique déployée (C1..C11). |
| `runtime_kind` | `string` | `"compute"` | edge | compute | compute-gpu | data | ops | security. |
| `substrate` | `string` | `"k8s"` | Substrat cible. Ce module provisionne le substrat 'k8s' (AKS). |
| `profile` | `string` | `"S"` | Profil de dimensionnement (S | M | L | XL). |
| `node_count` | `number` | `1` | Nombre de nœuds du pool système AKS. |
| `image_registry` | `string` | `"registry.aisia.fr"` | Registry des images AISIA (utilisé pour le tagging ; l'app est déployée via terraform-aisia-cluster). |
| `image_tag` | `string` | `"v6.14.54"` | Tag d'image AISIA à déployer (utilisé pour le tagging Azure). |
| `domain` | `string` | `""` | Domaine custom de l'org (vide = *.aisia.fr). |
| `tier` | `string` | `"saas"` | Offre tarifaire AISIA (saas | baas | paas). |
| `gpu_enabled` | `bool` | `false` | Provisionner un node pool GPU (Standard_NC4as_T4_v3 par défaut). |
| `location` | `string` | `"francecentral"` | Région Azure (francecentral par défaut pour conformité RGPD). |
| `resource_group` | `string` | `"aisia-aks-rg"` | Nom du Resource Group Azure dédié (créé par le module). |
| `cluster_name` | `string` | `"aisia-aks"` | Nom logique du cluster AKS (préfixe des ressources). |
| `vm_size` | `string` | `"Standard_D2s_v3"` | Taille VM Azure des nœuds AKS (Standard_D2s_v3 = 2 vCPU / 8 GB RAM). |
| `k8s_version` | `string` | `null` | Version Kubernetes AKS (null = version recommandée par Azure). |
| `gpu_vm_size` | `string` | `"Standard_NC4as_T4_v3"` | Taille VM du pool GPU optionnel (Standard_NC4as_T4_v3 = 1x NVIDIA T4). |
| `private_cluster_enabled` | `bool` | `true` | API server AKS privée (joignable depuis le VNet, un VPN ou un bastion). Vrai par défaut. Faux exige api_server_authorized_ip_ranges. Changer ce réglage sur un cluster existant le recrée. |
| `api_server_authorized_ip_ranges` | `list(string)` | `[]` | Plages IP autorisées sur l'API server publique (utilisées seulement si private_cluster_enabled = false) ; 0.0.0.0/0 refusé. |
| `network_policy` | `string` | `"azure"` | Moteur de NetworkPolicy Kubernetes du cluster AKS (azure ou calico). |
| `gpu_pools` | `map(object({` | `{}` | Pools de nœuds GPU optionnels pour exécuter localement les modèles à poids ouverts : map nom du pool vers définition (gpu_class, gpu_count, node_count, disque des modèles…). Vide = aucun GPU, aucun coût. Le profil <classe>-x<n> est exporté dans AISIA_HARDWARE_PROFILE. |
| `primary_gpu_pool` | `string` | `""` | Pool dont le profil matériel est exporté dans AISIA_HARDWARE_PROFILE (sortie `aisia_env`). Vide = premier pool par ordre alphabétique. |

### Outputs (parité `outputs.tf`)

| Name | Description |
|------|-------------|
| `cluster_name` | Nom du cluster AKS. |
| `cluster_endpoint` | Endpoint du control plane AKS (API server URL). |
| `kube_config_raw` | Kubeconfig brut du cluster AKS (sensible — à stocker dans un secret). |
| `client_certificate` | Certificat client AKS (base64). |
| `client_key` | Clé client AKS (base64). |
| `cluster_ca_certificate` | CA certificate AKS (base64). |
| `kubeconfig_command` | Commande pour récupérer le kubeconfig localement via az CLI. |
| `resource_group_name` | Nom du Resource Group AKS créé par le module. |
| `location` | Région Azure du déploiement. |
| `gpu_pool_enabled` | Un node pool GPU a-t-il été provisionné ? |
| `aisia_hardware_profile` | Profil matériel AISIA du pool principal (ex. h100-x8), vide sans pool GPU. Valeur de AISIA_HARDWARE_PROFILE. |
| `aisia_env` | Variables d'environnement à passer à la stack AISIA (extra_env de terraform-aisia-cluster / terraform-aisia-swarm) : AISIA_HARDWARE_PROFILE. Vide sans pool GPU. |
| `gpu_pools` | Pools GPU déclarés : profil, type d'instance fournisseur, GPUs par nœud, VRAM par GPU, nombre de nœuds et liens (documentation, prix officiel). |
| `gpu_pricing_urls` | Page de prix officielle du fournisseur par pool GPU. Aucun prix n'est stocké dans ce module : le tarif dépend de la région, du contrat et du moment. |
| `gpu_model_store_path` | Chemin des modèles sur les nœuds GPU (disque local, jamais NFS). |
<!-- END_TF_DOCS -->

<!-- TF-MODULE-DOCS:09_publications -->
## Documentation AISIA

- **Documentation produit** : [aisia.fr/docs](https://aisia.fr/docs)
- **Référence API** : [aisia.fr/docs/api](https://aisia.fr/docs/api)
- **Provider Terraform** : [aisia-foundation/aisia](https://registry.terraform.io/providers/aisia-foundation/aisia/latest/docs)
- **Guide d'implémentation** : [getting-started](https://registry.terraform.io/providers/aisia-foundation/aisia/latest/docs/guides/getting-started)
- **Version du module** : **v6.14.54**

<!-- TF-REGISTRY-STATUS -->
## Version et registre public

Cette page documente la version **v6.14.54**, commune au provider et aux modules. La page du registre indique la dernière version publiée.

| Artefact | Registre public |
|----------|-----------------|
| Provider `aisia-foundation/aisia` | [page du registre](https://registry.terraform.io/providers/aisia-foundation/aisia/latest/docs) |
| Module `terraform-aisia-cluster` (`aisia-foundation/cluster/aisia`) | [page du registre](https://registry.terraform.io/modules/aisia-foundation/cluster/aisia/latest) |
| Module `terraform-aisia-swarm` (`aisia-foundation/swarm/aisia`) | [page du registre](https://registry.terraform.io/modules/aisia-foundation/swarm/aisia/latest) |
| Module `terraform-aws-aisia` (`aisia-foundation/aisia/aws`) | [page du registre](https://registry.terraform.io/modules/aisia-foundation/aisia/aws/latest) |
| Module `terraform-azure-aisia` (`aisia-foundation/aisia/azure`) | [page du registre](https://registry.terraform.io/modules/aisia-foundation/aisia/azure/latest) |
| Module `terraform-google-aisia` (`aisia-foundation/aisia/google`) | [page du registre](https://registry.terraform.io/modules/aisia-foundation/aisia/google/latest) |
| Module `terraform-ovh-aisia` (`aisia-foundation/aisia/ovh`) | [page du registre](https://registry.terraform.io/modules/aisia-foundation/aisia/ovh/latest) |
| Module `terraform-scaleway-aisia` (`aisia-foundation/aisia/scaleway`) | [page du registre](https://registry.terraform.io/modules/aisia-foundation/aisia/scaleway/latest) |

Une version publiée ne dit pas que le produit est complet.

**Niveau de preuve** : seuls `terraform validate` et `terraform plan` sont visés par la preuve ; **aucun `apply` réel** n'a été exécuté sur un cloud (un `apply` sur AWS, Azure et Google est décidé depuis le 2026-11-30 et attend les comptes et le plafond de dépense du fondateur). Preuve reproductible : `scripts/ops/terraform_plan_proof.py --execute` (rapport daté par exemple de module ; un `plan` non rejoué ou qui exige des identifiants reste NON TESTÉ ou ÉCHOUÉ, jamais présenté comme réussi).

