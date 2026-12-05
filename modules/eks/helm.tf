terraform {
  required_providers {
    helm = {
      source = "hashicorp/helm"
    }
  }
}

resource "null_resource" "kubeconfig" {
  depends_on = [
    aws_eks_node_group.main,
    aws_eks_access_policy_association.main
  ]
  provisioner "local-exec" {
    command = <<-EOT
      aws eks update-kubeconfig --name ${var.env} --region us-east-1 &&
      for i in $(seq 1 60); do
        kubectl cluster-info >/dev/null 2>&1 && exit 0
        sleep 10
      done
      kubectl cluster-info
      exit 1
    EOT
  }
}

resource "helm_release" "nginx_ingress" {
  depends_on = [null_resource.kubeconfig]
  name       = "ingress-nginx"
  repository = "https://kubernetes.github.io/ingress-nginx"
  chart      = "ingress-nginx"
  namespace  = "tools"
  create_namespace = true
  upgrade_install = true
  values     = [file("${path.module}/helm-values/ingress.yml")]

}

resource "helm_release" "external-dns" {
  depends_on = [null_resource.kubeconfig]
  name       = "external-dns"
  repository = "https://kubernetes-sigs.github.io/external-dns/"
  chart      = "external-dns"
  version    = "1.24.0"
  namespace  = "tools"
  create_namespace = true
  upgrade_install = true
  set {
    name  = "policy"
    value = "sync"
  }

  set {
    name  = "provider.name"
    value = "aws"
  }
}