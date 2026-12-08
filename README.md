<!-- GENERATED:09_publications:start -->
<!--
  GÉNÉRÉ — ne pas éditer à la main.
  Source: scripts/generate/09_publications.py
  Régénérer: python3 scripts/aisia.py regen
  Gate deploy: python3 scripts/release/deploy.py <ver> --mode docs
-->

# terraform-azure-aisia

> **Runtime mesuré le 8 décembre 2026** : `/health` **v6.14.49**. Registry public **6.14.49**, publié le 3 décembre 2026. Le code privé du monolithe est **v6.14.50** et n'est pas cette publication. Le tableau est un catalogue daté, pas un nombre de modèles utilisables — module registry — bootstrap Azure + substrat AISIA

## Cœur d'AISIA (identité produit)

AISIA est le **chef d'orchestre IA local-first** en **SaaS, BaaS et PaaS** : une requête entre, le meilleur modèle (local ou cloud) exécute, la réponse sort traçable et gouvernée. Déploiement Terraform sur AWS, Azure, Google Cloud, OVH ou Scaleway — ou instance opérée.

**Fonction première** : orchestrer chaque requête IA en **local-first** (Ollama sur cluster)
puis cloud si nécessaire — via `BanditRouter`, pas un simple reverse-proxy.

**Différenciation** : orchestration local-first — pas un proxy LLM stateless, et pas un proxy d'adresses IP. Le nombre de modèles du tableau est un catalogue daté, pas le nombre de modèles utilisables.

| vs proxy LLM | AISIA |
|--------------|-------|
| 1 provider fixe | **174** moteurs IA |
| Catalogue modèles | **9568** modèles |
| Modèles locaux dans ce catalogue daté | **44** / 167 catalogués |
| Stateless | Qdrant + audit AI Act + multi-tenant |
| SaaS opaque | Déployable Swarm/K8s — runtime mesuré **v6.14.49** le 8 décembre 2026 |

Documentation : [README racine](../../../../README.md) ·
[Product Identity](../../../../specification/03-Project-State/Product-Identity-AISIA.md)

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
  version = "6.14.49"

  org_id      = "acme"
  service_key = "C1"
  image_tag   = "v6.14.49"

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
  version = "6.14.49"

  image_tag = "v6.14.49"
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
| `image_tag` | Tag d'image AISIA (pour tagging Azure) | `string` | `"v6.14.49"` | non |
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

## Prérequis

- OpenTofu >= 1.5 ou Terraform >= 1.5
- Provider `hashicorp/azurerm ~> 4.0`
- `az login` ou variables ARM_* d'environnement
- `provider "kubernetes"` configuré dans le root module avec les outputs sensibles
- Module `aisia-foundation/cluster/aisia` 6.14.1 pour déployer l'application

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
| `image_tag` | `string` | `"v6.14.49"` | Tag d'image AISIA à déployer (utilisé pour le tagging Azure). |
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
<!-- END_TF_DOCS -->

<!-- TF-MODULE-DOCS:09_publications -->
## Documentation AISIA

- **Documentation produit** : [aisia.fr/docs](https://aisia.fr/docs)
- **Référence API** : [api.aisia.fr/docs](https://api.aisia.fr/docs)
- **Provider Terraform** : [aisia-foundation/aisia](https://registry.terraform.io/providers/aisia-foundation/aisia/latest/docs)
- **Guide d'implémentation** : [getting-started](https://registry.terraform.io/providers/aisia-foundation/aisia/latest/docs/guides/getting-started)
- **Version module / code** : **v6.14.49**
- **PROD LIVE documentaire** : **v6.14.49** (runtime mesuré le 8 décembre 2026 ; le code privé du monolithe est v6.14.50 et n'est pas cette publication)

<!-- TF-REGISTRY-STATUS -->
## Statut publication registry (honnête)

> Mesuré à la régénération docs · **version code TF** **v6.14.49** (`VERSION` modules + provider) · runtime mesuré **v6.14.49** le 8 décembre 2026.

| Artefact | Repo | Public registry.terraform.io |
|----------|------|------------------------------|
| Provider `aisia-foundation/aisia` | `6.14.49` | **6.14.49** |
| Module `terraform-aisia-cluster` (`cluster/aisia`) | `6.14.49` | **6.14.49** |
| Module `terraform-aisia-swarm` (`swarm/aisia`) | `6.14.49` | **6.14.49** |
| Module `terraform-aws-aisia` (`aisia/aws`) | `6.14.49` | **6.14.49** |
| Module `terraform-azure-aisia` (`aisia/azure`) | `6.14.49` | **6.14.49** |
| Module `terraform-google-aisia` (`aisia/google`) | `6.14.49` | **6.14.49** |
| Module `terraform-ovh-aisia` (`aisia/ovh`) | `6.14.49` | **6.14.49** |
| Module `terraform-scaleway-aisia` (`aisia/scaleway`) | `6.14.49` | **6.14.49** |

HCP privé (`app.terraform.io/AISIA`) : modules + provider publiés via `scripts/ops/publish_terraform.sh --apply` (mesuré hors ce tableau). Le module Google public se vérifie sur l'API registry avant d'écrire une couverture. Une version publiée ne dit pas que le produit est complet.

**Niveau de preuve** : seuls `terraform validate` et `terraform plan` sont visés par la preuve ; **aucun `apply` réel** n'a été exécuté sur un cloud (un `apply` sur AWS, Azure et Google est décidé depuis le 2026-11-30 et attend les comptes et le plafond de dépense du fondateur). Preuve reproductible : `scripts/ops/terraform_plan_proof.py --execute` (rapport daté par exemple de module ; un `plan` non rejoué ou qui exige des identifiants reste NON TESTÉ ou ÉCHOUÉ, jamais présenté comme réussi).

