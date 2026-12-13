resource "aws_s3_bucket" "artifacts" {
  bucket_prefix = "${var.project_name}-artifacts-"
  force_destroy = true
}

resource "aws_codestarconnections_connection" "github" {
  name          = "springboot-gh-conn"
  provider_type = "GitHub"
}

resource "aws_codebuild_project" "build_and_scan" {
  name          = "${var.project_name}-build"
  service_role  = aws_iam_role.codebuild_role.arn
  build_timeout = 20

  artifacts {
    type = "CODEPIPELINE"
  }

  environment {
    compute_type                = "BUILD_GENERAL1_MEDIUM"
    image                       = "aws/codebuild/amazonlinux-aarch64-standard:3.0"
    type                        = "ARM_CONTAINER"
    privileged_mode             = true # Required for Docker builds
    image_pull_credentials_type = "CODEBUILD"

    environment_variable {
      name  = "IMAGE_REPO_NAME"
      value = aws_ecr_repository.app.name
    }
    environment_variable {
      name  = "ECS_EXECUTION_ROLE_ARN"
      value = aws_iam_role.ecs_execution_role.arn
    }
    environment_variable {
      name  = "ECS_TASK_ROLE_ARN"
      value = aws_iam_role.ecs_task_role.arn
    }
    environment_variable {
      name  = "DB_JDBC_URL"
      value = "jdbc:postgresql://${aws_rds_cluster.main.endpoint}:${aws_rds_cluster.main.port}/${aws_rds_cluster.main.database_name}"
    }
    environment_variable {
      name  = "DB_SECRET_ARN"
      value = aws_rds_cluster.main.master_user_secret[0].secret_arn
    }
  }

  source {
    type      = "CODEPIPELINE"
    buildspec = "buildspec.yml"
  }
}

# CodeDeploy Application & Blue/Green Deployment Group
resource "aws_codedeploy_app" "ecs" {
  compute_platform = "ECS"
  name             = "${var.project_name}-cd-app"
}

resource "aws_codedeploy_deployment_group" "ecs_bg" {
  app_name               = aws_codedeploy_app.ecs.name
  deployment_group_name  = "${var.project_name}-cd-dg"
  deployment_config_name = "CodeDeployDefault.ECSCanary10Percent5Minutes"
  service_role_arn       = aws_iam_role.codedeploy_role.arn

  auto_rollback_configuration {
    enabled = true
    events  = ["DEPLOYMENT_FAILURE", "DEPLOYMENT_STOP_ON_ALARM"]
  }

  blue_green_deployment_config {
    deployment_ready_option {
      action_on_timeout = "CONTINUE_DEPLOYMENT"
    }
    terminate_blue_instances_on_deployment_success {
      action                           = "TERMINATE"
      termination_wait_time_in_minutes = 5
    }
  }

  deployment_style {
    deployment_option = "WITH_TRAFFIC_CONTROL"
    deployment_type   = "BLUE_GREEN"
  }

  ecs_service {
    cluster_name = aws_ecs_cluster.main.name
    service_name = aws_ecs_service.app.name
  }

  load_balancer_info {
    target_group_pair_info {
      prod_traffic_route { listener_arns = [aws_lb_listener.prod.arn] }
      test_traffic_route { listener_arns = [aws_lb_listener.test.arn] }
      target_group { name = aws_lb_target_group.blue.name }
      target_group { name = aws_lb_target_group.green.name }
    }
  }
}

# CodePipeline (Source -> Test/Build/Scan -> Deploy)
resource "aws_codepipeline" "pipeline" {
  name     = "${var.project_name}-pipeline"
  role_arn = aws_iam_role.codepipeline_role.arn

  artifact_store {
    location = aws_s3_bucket.artifacts.bucket
    type     = "S3"
  }

  stage {
    name = "Source"
    action {
      name             = "GitHub_Source"
      category         = "Source"
      owner            = "AWS"
      provider         = "CodeStarSourceConnection"
      version          = "1"
      output_artifacts = ["source_output"]

      configuration = {
        ConnectionArn    = aws_codestarconnections_connection.github.arn
        FullRepositoryId = var.github_repo
        BranchName       = "main"
      }
    }
  }

  stage {
    name = "Test_Build_And_Scan"
    action {
      name             = "Maven_Test_Docker_ECR_Scan"
      category         = "Build"
      owner            = "AWS"
      provider         = "CodeBuild"
      input_artifacts  = ["source_output"]
      output_artifacts = ["build_output"]
      version          = "1"

      configuration = {
        ProjectName = aws_codebuild_project.build_and_scan.name
      }
    }
  }

  stage {
    name = "Deploy"
    # Option A: Blue/Green Deployment via CodeDeploy
    dynamic "action" {
      for_each = var.deployment_strategy == "BLUE_GREEN" ? [1] : []
      content {
        name            = "ECS_BlueGreen_Deploy"
        category        = "Deploy"
        owner           = "AWS"
        provider        = "CodeDeployToECS"
        input_artifacts = ["build_output"]
        version         = "1"

        configuration = {
          ApplicationName                = aws_codedeploy_app.ecs.name
          DeploymentGroupName            = aws_codedeploy_deployment_group.ecs_bg.deployment_group_name
          TaskDefinitionTemplateArtifact = "build_output"
          TaskDefinitionTemplatePath     = "taskdef.json"
          AppSpecTemplateArtifact        = "build_output"
          AppSpecTemplatePath            = "appspec.yaml"
          Image1ArtifactName             = "build_output"
          Image1ContainerName            = "IMAGE1_NAME"
        }
      }
    }

    # Option B: Standard Rolling Deployment via ECS Provider
    dynamic "action" {
      for_each = var.deployment_strategy == "ROLLING" ? [1] : []
      content {
        name            = "ECS_Rolling_Deploy"
        category        = "Deploy"
        owner           = "AWS"
        provider        = "ECS"
        input_artifacts = ["build_output"]
        version         = "1"

        configuration = {
          ClusterName = aws_ecs_cluster.main.name
          ServiceName = aws_ecs_service.app.name
          FileName    = "imagedefinitions.json"
        }
      }
    }
  }
}