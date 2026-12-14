resource "null_resource" "kubeconfig" {
  depends_on = [aws_eks_node_group.main]
  provisioner "local-exec" {
    command = "aws eks update-kubeconfig --name ${var.env}"
  }
  
}
resource "helm_release" "nginx_ingress" {
  depends_on = [
    null_resource.kubeconfig,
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
    null_resource.kubeconfig,
    aws_eks_access_policy_association.main
  ]
  name       = "external-dns"
  repository = "https://kubernetes-sigs.github.io/external-dns/"
  chart      = "external-dns"
  version    = "1.24.0"
  namespace  = "tools"
  create_namespace = true
  upgrade_install = true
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

resource "helm_release" "argo_cd" {
  depends_on = [
    null_resource.kubeconfig,
    aws_eks_access_policy_association.main
  ]
  name       = "argo-cd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = "5.0.0"
  namespace  = "tools"
  create_namespace = true
  upgrade_install = true

  set = [
    {
      name  = "global.domain"
      value = "argo.${var.env}.rdevops.online"
    },
    {
      name  = "server.ingress.enabled"
      value = "true"
    }
   
   
  ]
}