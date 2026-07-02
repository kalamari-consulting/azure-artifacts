resource "azurerm_service_plan" "regional_appsvc_plan" {
  count               = local.const_number_of_origins
  location            = count.index == 0 ? var.main_region_rg.location : var.secondary_region_rg.location
  name                = "${var.app_name_prefix}-${count.index == 0 ? "main" : "secondary"}-svcplan"
  resource_group_name = count.index == 0 ? var.main_region_rg.name : var.secondary_region_rg.name
  os_type             = var.svc_plan_config.os_type
  sku_name            = var.svc_plan_config.sku
  tags                = var.tags
}

resource "azurerm_linux_web_app" "regional_webapp" {
  count               = local.const_number_of_origins
  service_plan_id     = azurerm_service_plan.regional_appsvc_plan[count.index].id
  name                = "${var.app_name_prefix}-${count.index == 0 ? "main" : "secondary"}-app"
  location            = count.index == 0 ? var.main_region_rg.location : var.secondary_region_rg.location
  resource_group_name = count.index == 0 ? var.main_region_rg.name : var.secondary_region_rg.name
  https_only = true
  tags                = var.tags
  
  site_config {
    always_on  = true
    ip_restriction_default_action     = "Deny"

    # Secure access to only allow Front Door traffic
    ip_restriction {
      service_tag = "AzureFrontDoor.Backend"
      name        = "Allow Only Front Door"
      priority    = 100
      action      = "Allow"
      headers { x_azure_fdid = [azurerm_cdn_frontdoor_profile.fd_profile.resource_guid] }
    }
    application_stack {
    node_version = "24-lts"
    }
  }
}


# 4. Global Layer: Azure Front Door Setup
resource "azurerm_cdn_frontdoor_profile" "fd_profile" {
  sku_name            = "Standard_AzureFrontDoor"
  name                = "${var.app_name_prefix}-fd-profile"
  resource_group_name = var.main_region_rg.name
  tags                = var.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_cdn_frontdoor_endpoint" "fd_endpoint" {
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.fd_profile.id
  name                     = "${var.app_name_prefix}-fd-endpoint"
  tags                     = var.tags
}

resource "azurerm_cdn_frontdoor_origin_group" "fd_origin_group" {
  name                     = "${var.app_name_prefix}-fd-origin-group"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.fd_profile.id

  health_probe {
    request_type        = "GET"
    path                = "/"
    protocol            = "Http"
    interval_in_seconds = 60
  }

  load_balancing {
    sample_size                        = 4
    successful_samples_required        = 3
    additional_latency_in_milliseconds = 50
  }
}

resource "azurerm_cdn_frontdoor_origin" "regional_origin" {
  count                         = local.const_number_of_origins 
  name                          = "${var.app_name_prefix}${count.index == 0 ? "main" : "secondary"}-origin"
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.fd_origin_group.id

  host_name          = azurerm_linux_web_app.regional_webapp[count.index].default_hostname
  origin_host_header = azurerm_linux_web_app.regional_webapp[count.index].default_hostname

  priority                       = count.index == 0 ? 1 : local.secondary_fd_origin_priority
  weight                         = 1000
  http_port                      = 80
  https_port                     = 443
  certificate_name_check_enabled = false
}

resource "azurerm_cdn_frontdoor_route" "fd_route" {
  # ... (link to endpoint, origin group, and origins)
  name                          = "${var.app_name_prefix}-fd-route"
  cdn_frontdoor_endpoint_id     = azurerm_cdn_frontdoor_endpoint.fd_endpoint.id
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.fd_origin_group.id
  cdn_frontdoor_origin_ids = [
    azurerm_cdn_frontdoor_origin.regional_origin[0].id,
    azurerm_cdn_frontdoor_origin.regional_origin[1].id
  ]
  supported_protocols = ["Http", "Https"]
  patterns_to_match   = ["/*"]
  forwarding_protocol = "MatchRequest"
  depends_on = [
    azurerm_cdn_frontdoor_origin.regional_origin[0],
    azurerm_cdn_frontdoor_origin.regional_origin[1]
  ]
}

