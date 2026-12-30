resource "aws_athena_workgroup" "lab" {
  name          = "pb02-investigation"
  force_destroy = false
  configuration {
    enforce_workgroup_configuration = true
    bytes_scanned_cutoff_per_query  = 104857600
    result_configuration {
      output_location       = "s3://${aws_s3_bucket.evidence.bucket}/${local.results}"
      expected_bucket_owner = var.expected_account_id
      encryption_configuration {
        encryption_option = "SSE_S3"
      }
    }
  }
}

resource "aws_glue_catalog_database" "lab" {
  name = "pb02_investigation"
}

# CloudTrailInputFormat expands the Records array. Keep manifests outside this location.
resource "aws_glue_catalog_table" "events" {
  name          = "cloudtrail_events"
  database_name = aws_glue_catalog_database.lab.name
  table_type    = "EXTERNAL_TABLE"
  parameters    = { EXTERNAL = "TRUE", classification = "cloudtrail" }
  storage_descriptor {
    location      = "s3://${aws_s3_bucket.evidence.bucket}/${local.original}"
    input_format  = "com.amazon.emr.cloudtrail.CloudTrailInputFormat"
    output_format = "org.apache.hadoop.hive.ql.io.HiveIgnoreKeyTextOutputFormat"
    ser_de_info {
      serialization_library = "org.apache.hive.hcatalog.data.JsonSerDe"
    }
    columns {
      name = "useridentity"
      type = "struct<type:string,principalid:string,arn:string,accountid:string,invokedby:string,sessioncontext:struct<sessionissuer:struct<type:string,principalid:string,arn:string,accountid:string,username:string>>>"
    }
    dynamic "columns" {
      for_each = ["eventtime", "eventsource", "eventname", "awsregion", "sourceipaddress", "useragent", "errorcode", "errormessage", "requestparameters", "responseelements", "requestid", "eventid", "recipientaccountid", "eventcategory"]
      content {
        name = columns.value
        type = "string"
      }
    }
  }
}

output "investigation" {
  description = "Private acquisition destinations and query context."
  value = {
    original_logs = aws_glue_catalog_table.events.storage_descriptor[0].location
    manifests     = "s3://${aws_s3_bucket.evidence.bucket}/manifests/"
    configuration = "s3://${aws_s3_bucket.evidence.bucket}/configuration/"
    investigation = "s3://${aws_s3_bucket.evidence.bucket}/investigation/"
    results       = aws_athena_workgroup.lab.configuration[0].result_configuration[0].output_location
    workgroup     = aws_athena_workgroup.lab.name
    database      = aws_glue_catalog_database.lab.name
    table         = aws_glue_catalog_table.events.name
  }
}
