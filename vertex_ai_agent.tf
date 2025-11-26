# vertex_ai_agent.tf
# Architecture: Dialogflow CX (Stable)
# Reason: Selected to bypass local ARM64/Rust compilation issues with Reasoning Engine.

# --- 1. Define the Stable Agent (Dialogflow CX) ---
# vertex_ai_agent.tf (The fix for the warning)

resource "google_dialogflow_cx_agent" "chatbot_agent" {
  provider = google-beta
  display_name          = "Industrialized Chatbot Agent"
  location              = "europe-west2"
  default_language_code = "en"
  time_zone             = "Europe/London" 
  
  # 👇 FIX STARTS HERE
  advanced_settings {
    logging_settings {
      enable_stackdriver_logging = true
    }
  }
  # 👆 FIX ENDS HERE

  # ... (rest of the resource)
}

# --- 2. IAM: Allow Agent to Call Cloud Function ---
# This grants the CX Agent permission to invoke your secure Cloud Function.
resource "google_cloudfunctions2_function_iam_member" "agent_invokes_cf" {
  cloud_function = google_cloudfunctions2_function.cf_standard.name
  role           = "roles/cloudfunctions.invoker"
  
  # The member is the Dialogflow Service Agent (P4SA)
  member         = "serviceAccount:service-${data.google_project.current.number}@gcp-sa-dialogflow.iam.gserviceaccount.com"
  location       = "europe-west2"
}

# --- 3. Webhook: Connect Agent to Cloud Function ---
resource "google_dialogflow_cx_webhook" "lead_capture_webhook" {
  provider       = google-beta
  parent         = google_dialogflow_cx_agent.chatbot_agent.id
  display_name   = "LeadCaptureHandler"
  
  generic_web_service {
    uri = google_cloudfunctions2_function.cf_standard.service_config[0].uri
    
    # The Agent uses its service agent to invoke the function.
    # We already granted permission in resource "agent_invokes_cf" above.
  }
}

# --- 4. Intent: Lead Capture & Qualification ---
resource "google_dialogflow_cx_intent" "lead_capture_intent" {
  provider     = google-beta
  parent       = google_dialogflow_cx_agent.chatbot_agent.id
  display_name = "Lead Capture & Qualification"
  priority     = 100
  
  # Training Phrases
  training_phrases {
    parts { text = "I want to speak to an advisor" }
    repeat_count = 1
  }
  training_phrases {
    parts { text = "How can I invest with you?" }
    repeat_count = 1
  }
  training_phrases {
    parts { text = "Can you tell me about your services?" }
    repeat_count = 1
  }
  training_phrases {
    parts { text = "I need help with my finances" }
    repeat_count = 1
  }
  training_phrases {
    parts { text = "Book a consultation" }
    repeat_count = 1
  }
  training_phrases {
    parts { text = "I'm interested in working with Iapetus AI" }
    repeat_count = 1
  }

  # Parameters to Collect (Slots)
  parameters {
    id          = "full_name"
    entity_type = "projects/-/locations/-/agents/-/entityTypes/sys.person"
    is_list     = false
    redact      = false
  }
  
  parameters {
    id          = "email_address"
    entity_type = "projects/-/locations/-/agents/-/entityTypes/sys.email"
    is_list     = false
    redact      = false
  }
  
  parameters {
    id          = "area_of_interest"
    # Creating a custom entity type inline is complex, so we'll map this to sys.any for now 
    # or you can create a separate google_dialogflow_cx_entity_type resource.
    # For simplicity/robustness in this "easiest plan", we use sys.any.
    entity_type = "projects/-/locations/-/agents/-/entityTypes/sys.any"
    is_list     = false
    redact      = false
  }
}