locals {
    secondary_fd_origin_priority = var.front_door_failover_config_type_for_webapp == "active-active" ? 1 : 2
    const_number_of_origins = 2
}