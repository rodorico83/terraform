locals {
  common_tags = {
    ManagedBy   = "Terraform"
    Environment = var.environment
  }

  # Host del emisor OIDC del cluster, sin esquema. Es la clave sobre la que se
  # construyen las condiciones sub/aud de cualquier trust policy IRSA.
  oidc_issuer = replace(aws_iam_openid_connect_provider.eks.url, "https://", "")

  backup_enabled = var.backup_config.enabled

  # Recursos de BBDD gestionadas gestionados en este módulo
  db_backup_arns = concat(
    [aws_db_instance.postgres.arn],
      var.enableDynamoDB ? [aws_dynamodb_table.production_table[0].arn] : []
  )

}
