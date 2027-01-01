resource "null_resource" "kubeconfig" {

  triggers = {
    always =timestamp()
  }
  provisioner "local-exec" {
    command = "aws eks update-kubeconfig --name ${var.env}"
  }
  
}
resource "helm_release" "nginx_ingress" {
  depends_on = [
    null_resource.kubeconfig
  ]
  name       = "ingress-nginx"
  repository = "https://kubernetes.github.io/ingress-nginx"
  chart      = "ingress-nginx"
  namespace  = "tools"
  create_namespace = true
  upgrade_install = true
  wait             = false
  wait_for_jobs    = false
  timeout          = 300
  values     = [file("${path.module}/helm-values/ingress.yml")]

}

resource "helm_release" "external-dns" {
  depends_on = [
    null_resource.kubeconfig
  ]
  name       = "external-dns"
  repository = "https://kubernetes-sigs.github.io/external-dns/"
  chart      = "external-dns"
  version    = "1.24.0"
  namespace  = "tools"
  create_namespace = true
  upgrade_install = true
  wait             = false
  wait_for_jobs    = false
  timeout          = 300
  set = [
    {
      name  = "policy"
      value = "sync"
    },
    {
      name  = "provider.name"
      value = "aws"
    }
  ]
}

resource "helm_release" "argocd" {
  depends_on = [
    null_resource.kubeconfig,
    helm_release.nginx_ingress
  ]
  name       = "argo-cd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  namespace  = "tools"
  create_namespace = true
  upgrade_install = true
  wait             = false
  wait_for_jobs    = false
  timeout          = 300
  values     = [file("${path.module}/helm-values/argo.yml")]

  set = [
    {
      name  = "global.domain"
      value = "argocd-${var.env}.sdevops09.shop"
    }
    
   
  
   
   
  ]
}


resource "helm_release" "external-secrets" {
  depends_on = [
    null_resource.kubeconfig,
    helm_release.nginx_ingress
  ]
  name       = "external-secrets"
  repository = "https://charts.external-secrets.io"
  chart      = "external-secrets"
  namespace  = "tools"
  create_namespace = true
  upgrade_install = true
  wait             = false
  wait_for_jobs    = false
  timeout          = 300

}

resource "null_resource" "external-secrets-store" {
depends_on = [ helm_release.external-secrets ]

  provisioner "local-exec" {
    command = <<TFEOF
kubectl wait --for=jsonpath='{.subsets[*].addresses[*].ip}' endpoints/external-secrets-webhook -n tools --timeout=300s
kubectl apply -f - <<EOF
apiVersion: v1
kind: Secret
metadata:
  name: vault-token
  namespace: tools
data:
  token: ${base64encode(var.token)}
---
apiVersion: external-secrets.io/v1
kind: ClusterSecretStore
metadata:
  name: vault-backend
  namespace: tools
spec:
  provider:
    vault:
      server: "http://vault-internal.sdevops09.shop:8200"
      path: "roboshop-${var.env}"
      version: "v2"
      auth:
        tokenSecretRef:
          name: "vault-token"
          key: "token"
          namespace: "tools"



EOF
TFEOF
  }   
  
}

# prometheus
resource "helm_release" "prometheus" {
  depends_on = [
    null_resource.kubeconfig,
    helm_release.nginx_ingress
  ]
  name       = "kube-prometheus-stack"
  repository = "oci://ghcr.io/prometheus-community/charts"
  chart      = "kube-prometheus-stack"
  namespace  = "tools"
  create_namespace = true
  timeout           = 900
  wait              = true
  wait_for_jobs     = true
  cleanup_on_fail   = true
  values = [
    templatefile("${path.module}/helm-values/kube-stack.yml", {
      environment = var.env
    })
  ]
}

resource "null_resource" "prometheus_custom_resource_cleanup" {
  depends_on = [helm_release.prometheus]

  triggers = {
    release_id = helm_release.prometheus.id
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      set -e
      kubectl delete prometheus kube-prometheus-stack-prometheus -n tools --ignore-not-found --wait=true --timeout=10m
      kubectl delete alertmanager kube-prometheus-stack-alertmanager -n tools --ignore-not-found --wait=true --timeout=10m
    EOT
  }
}

# # Cluster Autoscaler
resource "helm_release" "cluster-autoscaler" {
  depends_on = [
    null_resource.kubeconfig
  ]

  name             = "cluster-autoscaler"
  repository       = "https://kubernetes.github.io/autoscaler"
  chart            = "cluster-autoscaler"
  namespace        = "tools"
  create_namespace = true
  upgrade_install  = true
  wait             = false
  timeout          = 300
  values     = [file("${path.module}/helm-values/kube-stack.yml")]

  set = [
    {
      name  = "image.tag"
      value = "v1.33.0"
    },
    {
      name  = "autoDiscovery.clusterName"
      value = var.env
    },
    {
      name  = "awsRegion"
      value = "us-east-1"
    }
    
  ]
}