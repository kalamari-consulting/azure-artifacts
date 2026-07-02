output "front_door_endpoint_url" {
    value = azurerm_cdn_frontdoor_endpoint.fd_endpoint.host_name
    description = "The URL of the Front Door endpoint."
}