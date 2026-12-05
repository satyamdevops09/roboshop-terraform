provider "helm" {
  kubernetes {
    host                   = aws_eks_cluster.main.endpoint
    cluster_ca_certificate = base64decode(aws_eks_cluster.main.certificate_authority[0].data)

    exec {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args = [
        "eks",
        "get-token",
        "--cluster-name",
        aws_eks_cluster.main.name,
        "--region",
        "us-east-1"
      ]
    }
  }
}

resource "helm_release" "nginx_ingress" {
  depends_on = [
    aws_eks_node_group.main,
    aws_eks_access_entry.access,
    aws_eks_access_policy_association.main
  ]
  name       = "ingress-nginx"
  repository = "https://kubernetes.github.io/ingress-nginx"
  chart      = "ingress-nginx"
  namespace  = "tools"
  create_namespace = true
  upgrade_install = true
  values     = [file("${path.module}/helm-values/ingress.yml")]

}

resource "helm_release" "external-dns" {
  depends_on = [
    aws_eks_node_group.main,
    aws_eks_access_entry.access,
    aws_eks_access_policy_association.main
  ]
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