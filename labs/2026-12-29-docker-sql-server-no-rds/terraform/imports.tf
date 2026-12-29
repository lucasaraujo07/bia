import {
  to = aws_security_group.ec2
  id = "sg-02ca49ce7cb8cebcc"
}

import {
  to = aws_security_group.rds
  id = "sg-0bf35d42465475beb"
}

import {
  to = aws_instance.sql_docker
  id = "i-01a27b6795b468092"
}

import {
  to = aws_db_option_group.backup_restore
  id = "backuprestoresqlserver"
}

import {
  to = aws_db_instance.sqlserver
  id = "sqlserver-docker"
}
