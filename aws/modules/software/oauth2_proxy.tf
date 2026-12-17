resource "kubernetes_namespace" "oauth2_proxy" {
  count = var.enable_oauth2_proxy ? 1 : 0
  metadata {
    name = "oauth2-proxy"
    labels = { "app.kubernetes.io/managed-by" = "terraform" }
  }
}

# Sincroniza client_secret y cookie_secret desde AWS Secrets Manager vía ESO
resource "kubectl_manifest" "oauth2_proxy_external_secret" {
  count           = var.enable_oauth2_proxy ? 1 : 0
  validate_schema = false

  yaml_body = yamlencode({
    apiVersion = "external-secrets.io/v1"
    kind       = "ExternalSecret"
    metadata = {
      name      = "oauth2-proxy-secrets"
      namespace = kubernetes_namespace.oauth2_proxy[0].metadata[0].name
    }
    spec = {
      refreshInterval = "1h"
      secretStoreRef = {
        name = "aws-secretsmanager"
        kind = "ClusterSecretStore"
      }
      target = {
        name           = "oauth2-proxy-secrets-k8s"
        creationPolicy = "Owner"
      }
      data = [
        {
          secretKey = "client-secret"
          remoteRef = {
            key      = var.oauth2_proxy.secret_name_sm
            property = "client_secret"
          }
        },
        {
          secretKey = "cookie-secret"
          remoteRef = {
            key      = var.oauth2_proxy.secret_name_sm
            property = "cookie_secret"
          }
        }
      ]
    }
  })

  depends_on = [kubernetes_namespace.oauth2_proxy, kubectl_manifest.cluster_secret_store]
}

resource "helm_release" "oauth2_proxy" {
  count            = var.enable_oauth2_proxy ? 1 : 0
  name             = "oauth2-proxy"
  repository       = "https://oauth2-proxy.github.io/manifests"
  chart            = "oauth2-proxy"
  version          = "7.12.6"
  namespace        = kubernetes_namespace.oauth2_proxy[0].metadata[0].name
  create_namespace = false

  values = [
    yamlencode({
      replicaCount = var.environment == "prod" ? max(2, var.oauth2_proxy.replicas) : var.oauth2_proxy.replicas

      nodeSelector = { "karpenter.sh/nodepool" = "low-cost-pool-infra" }

      podDisruptionBudget = {
        enabled      = var.environment == "prod"
        minAvailable = 1
      }

      resources = {
        requests = {
          cpu    = "50m"
          memory = "128Mi"
        }
        limits = {
          cpu    = "200m"
          memory = "256Mi"
        }
      }

      # Credenciales inyectadas desde el Secret creado por External Secrets
      config = {
        existingSecret = "oauth2-proxy-secrets-k8s"
        configFile     = <<-EOT
          provider = "oidc"
          oidc_issuer_url = "${var.oauth2_proxy.oidc_issuer_url}"
          client_id = "${var.oauth2_proxy.client_id}"
          redirect_url = "https://${var.oauth2_proxy.domain}/oauth2/callback"
          scope = "openid email profile"

          # Enrutamiento HTTP detrás de ingress-nginx
          http_address = "0.0.0.0:4180"
          reverse_proxy = true
          set_xauthrequest = true
          pass_user_headers = true
          pass_access_token = false
          pass_authorization_header = false

          # Cookies de sesión endurecidas para producción
          cookie_name = "_oauth2_proxy"
          cookie_secure = true
          cookie_httponly = true
          cookie_samesite = "lax"
          cookie_expire = "12h"
          cookie_refresh = "1h"
          cookie_domains = ${jsonencode(var.oauth2_proxy.cookie_domains)}
          whitelist_domains = ${jsonencode(var.oauth2_proxy.whitelist_domains)}

          # Restricción de acceso (ajusta según tu caso; "*" si controlas por grupo/App Client en Cognito)
          email_domains = ["*"]
          skip_provider_button = true
          code_challenge_method = "S256"
        EOT
      }

      ingress = {
        enabled          = true
        ingressClassName = "nginx"
        path             = "/oauth2"
        pathType         = "Prefix"
        hosts            = [var.oauth2_proxy.domain]
        annotations = {
          "cert-manager.io/cluster-issuer"               = "letsencrypt-${var.environment}"
          "nginx.ingress.kubernetes.io/backend-protocol" = "HTTP"
          "nginx.ingress.kubernetes.io/ssl-redirect"     = "true"
        }
        tls = [
          {
            hosts      = [var.oauth2_proxy.domain]
            secretName = "oauth2-proxy-tls"
          }
        ]
      }

      metrics = {
        enabled = true
        serviceMonitor = {
          enabled = true
          additionalLabels = {
            release = "kube-prometheus-stack"
          }
        }
      }
    })
  ]

  depends_on = [
    kubernetes_namespace.oauth2_proxy,
    kubectl_manifest.oauth2_proxy_external_secret,
    helm_release.nginx_ingress,
    helm_release.cert_manager,
    kubectl_manifest.karpenter_node_pool_infra
  ]
}