# Terraform >= 1.7. Fournisseurs simulés, sans identifiant ni ressource réelle.
mock_provider "azurerm" {
  mock_resource "azurerm_kubernetes_cluster" {
    defaults = {
      kube_config = [{}]
    }
  }
}
mock_provider "random" {}

variables {
  org_id      = "acme"
  service_key = "C1"
  node_count  = 2

}

run "capacity_without_gpu" {
  command = plan
  assert {
    condition     = azurerm_kubernetes_cluster.aks.default_node_pool[0].node_count == 2 && length(azurerm_kubernetes_cluster_node_pool.gpu_pool) == 0
    error_message = "Le plan doit respecter la capacité demandée et ne créer aucun pool GPU par défaut."
  }
}

# État éphémère de terraform test, fournisseurs simulés exclusivement.
run "simulate_provisioning" {
  command = apply
  assert {
    condition     = azurerm_kubernetes_cluster.aks.default_node_pool[0].node_count == 2 && length(azurerm_kubernetes_cluster_node_pool.gpu_pool) == 0
    error_message = "Le plan doit respecter la capacité demandée et ne créer aucun pool GPU par défaut."
  }
}

run "resize" {
  command = plan
  variables { node_count = 3 }
  assert {
    condition     = azurerm_kubernetes_cluster.aks.default_node_pool[0].node_count == 3
    error_message = "Le redimensionnement doit suivre node_count."
  }
}

run "reject_fractional_capacity" {
  command = plan
  variables { node_count = 1.5 }
  expect_failures = [var.node_count]
}

run "reject_negative_capacity" {
  command = plan
  variables { node_count = -1 }
  expect_failures = [var.node_count]
}

run "reject_unrestricted_access" {
  command = plan
  variables { api_server_authorized_ip_ranges = ["0.0.0.0/0"] }
  expect_failures = [var.api_server_authorized_ip_ranges]
}

run "reject_fractional_gpu_nodes" {
  command = plan
  variables {
    gpu_pools = { test = { gpu_class = "a100-80g", node_count = 1.5 } }
  }
  expect_failures = [var.gpu_pools]
}

run "reject_fractional_gpu_minimum" {
  command = plan
  variables {
    gpu_pools = { test = { gpu_class = "a100-80g", min_nodes = 0.5 } }
  }
  expect_failures = [var.gpu_pools]
}

run "reject_fractional_gpu_maximum" {
  command = plan
  variables {
    gpu_pools = { test = { gpu_class = "a100-80g", max_nodes = 1.5 } }
  }
  expect_failures = [var.gpu_pools]
}

run "reject_fractional_gpu_disk" {
  command = plan
  variables {
    gpu_pools = { test = { gpu_class = "a100-80g", model_disk_gb = 100.5 } }
  }
  expect_failures = [var.gpu_pools]
}
