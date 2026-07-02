variable "main_region_rg" {
  type        = object({
    name      = string
    location  = string
  })
  description = "Resource Group Name and location for the primary region."
}

variable "secondary_region_rg" {
  type        = object({
    name      = string
    location  = string
  })
  description = "Resource Group Name and location for the secondary region."
}

variable "app_name_prefix" {
  type        = string
  description = "Purpose of the application, used for tagging and identification."
  default     = "fdoor-webapp"
}

variable "svc_plan_config" {
  type = object({
    sku         = string
    os_type     = string
  })

  description = "Configuration for App Service Plans in both regions."
}


variable "front_door_failover_config_type_for_webapp" {
  type        = string
  description = "Type of Front Door failover configuration for the web app (e.g., active-active, active-passive)."
  validation {
    condition     = contains(["active-active", "active-passive"], var.front_door_failover_config_type_for_webapp)
    error_message = "Invalid failover configuration type. Must be 'active-active' or 'active-passive'."
  }
  default     = "active-active"
}

variable "tags" {
  type        = map(string)
  description = "Tags to apply to all resources."
  default     = {
    environment = "dev"
    project     = "front-door-webapp"
  }
}