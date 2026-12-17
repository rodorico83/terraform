resource "aws_kms_key" "backup_vault_key" {
  count                   = local.backup_enabled ? 1 : 0
  description             = "KMS key for AWS Backup vault in ${var.environment}"
  deletion_window_in_days = 30
  enable_key_rotation     = true
  tags                    = local.common_tags
}

resource "aws_backup_vault" "main" {
  count       = local.backup_enabled ? 1 : 0
  name        = "${var.environment}-${var.eks.cluster_name}-backup-vault"
  kms_key_arn = aws_kms_key.backup_vault_key[0].arn
  tags        = local.common_tags
}

resource "aws_iam_role" "aws_backup" {
  count = local.backup_enabled ? 1 : 0
  name  = "${var.environment}-aws-backup-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "backup.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
  tags = local.common_tags
}

resource "aws_iam_role_policy_attachment" "backup_policy" {
  count      = local.backup_enabled ? 1 : 0
  role       = aws_iam_role.aws_backup[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"
}

resource "aws_iam_role_policy_attachment" "restore_policy" {
  count      = local.backup_enabled ? 1 : 0
  role       = aws_iam_role.aws_backup[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores"
}

resource "aws_backup_plan" "db_and_disks" {
  count = local.backup_enabled ? 1 : 0
  name  = "${var.environment}-db-and-disks-plan"

  rule {
    rule_name         = "daily-backup"
    target_vault_name = aws_backup_vault.main[0].name
    schedule          = var.backup_config.schedule_cron
    start_window      = 60
    completion_window = 180

    lifecycle {
      cold_storage_after = var.backup_config.cold_storage_after_days
      delete_after       = var.backup_config.delete_after_days
    }

    dynamic "copy_action" {
      for_each = var.backup_config.copy_destination_vault != null ? [1] : []
      content {
        destination_vault_arn = var.backup_config.copy_destination_vault
        lifecycle {
          delete_after = coalesce(var.backup_config.copy_delete_after_days, var.backup_config.delete_after_days)
        }
      }
    }
  }

  tags = local.common_tags
}

# Selección por ARN para bases de datos (RDS / DynamoDB)
resource "aws_backup_selection" "databases" {
  count        = local.backup_enabled ? 1 : 0
  name         = "${var.environment}-databases-selection"
  iam_role_arn = aws_iam_role.aws_backup[0].arn
  plan_id      = aws_backup_plan.db_and_disks[0].id
  resources    = local.db_backup_arns
}

# Selección por etiqueta para volúmenes EBS (y otros recursos etiquetados)
resource "aws_backup_selection" "disks_by_tag" {
  count        = local.backup_enabled ? 1 : 0
  name         = "${var.environment}-disks-by-tag"
  iam_role_arn = aws_iam_role.aws_backup[0].arn
  plan_id      = aws_backup_plan.db_and_disks[0].id

  selection_tag {
    type  = "STRINGEQUALS"
    key   = var.backup_config.tag_key
    value = var.backup_config.tag_value
  }
}