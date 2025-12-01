# main.tf

terraform {
  required_version = ">= 1.0"
  backend "gcs" {
    bucket = "iapetusai-terraform-state"
    prefix = "cofound-ai/prod"
  }
}

provider "google" {
  region = "europe-west2" # London
}

# --- Variables ---
variable "org_id" {
  description = "Organization ID"
  type        = string
}

variable "billing_account_id" {
  description = "Billing Account ID"
  type        = string
}

# --- 1. The Production Folder ---
resource "google_folder" "cofound_prod" {
  display_name = "Cofound AI (Production)"
  parent       = "organizations/${var.org_id}"
}

# --- 2. Project Factory (The 3 Projects) ---
# We use the official Google module from the registry

module "project_platform" {
  source  = "terraform-google-modules/project-factory/google"
  version = "~> 14.0"

  name              = "cofound-platform-prod"
  random_project_id = true
  org_id            = var.org_id
  folder_id         = google_folder.cofound_prod.name
  billing_account   = var.billing_account_id

  activate_apis = [
    "run.googleapis.com",
    "firestore.googleapis.com",
    "cloudtasks.googleapis.com",
    "iamcredentials.googleapis.com",
    "firebase.googleapis.com",
    "secretmanager.googleapis.com"
  ]
}

module "project_secure_wedge" {
  source  = "terraform-google-modules/project-factory/google"
  version = "~> 14.0"

  name              = "cofound-secure-wedge"
  random_project_id = true
  org_id            = var.org_id
  folder_id         = google_folder.cofound_prod.name
  billing_account   = var.billing_account_id

  activate_apis = [
    "run.googleapis.com",
    "aiplatform.googleapis.com",
    "dlp.googleapis.com",
    "vision.googleapis.com",
    "firestore.googleapis.com",
    "storage.googleapis.com"
  ]
}

module "project_agents_os" {
  source  = "terraform-google-modules/project-factory/google"
  version = "~> 14.0"

  name              = "cofound-agents-os"
  random_project_id = true
  org_id            = var.org_id
  folder_id         = google_folder.cofound_prod.name
  billing_account   = var.billing_account_id

  activate_apis = [
    "run.googleapis.com",
    "aiplatform.googleapis.com",
    "gmail.googleapis.com",
    "sheets.googleapis.com",
    "pubsub.googleapis.com",
    "sqladmin.googleapis.com",
    "cloudfunctions.googleapis.com"
  ]
}

# --- 3. Security Policy (London Lock) ---
resource "google_org_policy_policy" "wedge_location_restriction" {
  name   = "projects/${module.project_secure_wedge.project_id}/policies/gcp.resourceLocations"
  parent = "projects/${module.project_secure_wedge.project_id}"

  spec {
    rules {
      values {
        allowed_values = ["in:europe-west2"]
      }
    }
  }
}