################################################################################
# DynamoDB Tables
################################################################################

resource "aws_dynamodb_table" "hotels" {
  name         = "${var.project_name}-hotels"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "hotelId"

  attribute {
    name = "hotelId"
    type = "S"
  }

  server_side_encryption {
    enabled = true
  }

  point_in_time_recovery {
    enabled = true
  }

  tags = {
    Name = "${var.project_name}-hotels"
  }
}

resource "aws_dynamodb_table" "reservations" {
  name         = "${var.project_name}-reservations"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "reservationId"

  attribute {
    name = "reservationId"
    type = "S"
  }

  attribute {
    name = "hotelId"
    type = "S"
  }

  global_secondary_index {
    name            = "hotelId-index"
    key_schema {
      attribute_name = "hotelId"
      key_type       = "HASH"
    }
    projection_type = "ALL"
  }

  server_side_encryption {
    enabled = true
  }

  point_in_time_recovery {
    enabled = true
  }

  tags = {
    Name = "${var.project_name}-reservations"
  }
}
