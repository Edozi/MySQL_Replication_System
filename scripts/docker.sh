#!/bin/bash

source scripts/utils.sh

########################################
# Verify Docker is installed
########################################
check_docker() {

    print_header "Checking Docker..."

    check_command docker

    success "Docker is installed."

}

########################################
# Wait for Docker daemon
########################################
wait_for_docker() {

    print_header "Waiting for Docker..."

    if docker info >/dev/null 2>&1; then
        success "Docker is ready."
    else
        error_exit "Docker has failed to start. Please start the docker service."
    fi


}


## Get the compose file to be used ##
get_compose_file() {

    if [[ "$ROLE" == "master" ]]; then
        echo "docker-compose.master.yml"
    else
        echo "docker-compose.slave.yml"
    fi

}

########################################
# Build Docker images
########################################
build_images() {

    print_header "Building Docker images..."

    if docker compose --env-file "$(get_env_file)" -f "$(get_compose_file)" build; then
        success "Docker images built successfully."
    else
        error_exit "Failed to build Docker images."
    fi

}

########################################
# Start Docker containers
########################################
start_containers() {

    print_header "Starting MySQL containers..."

    if docker compose --env-file "$(get_env_file)" -f "$(get_compose_file)" up -d; then
        success "Containers started successfully."
    else
        error_exit "Failed to start containers."
    fi

}

########################################
# Restart Docker containers
########################################
restart_containers() {

    print_header "Restarting MySQL containers..."

    if docker compose --env-file "$(get_env_file)" -f "$(get_compose_file)" restart; then
        success "Containers restarted successfully."
    else
        error_exit "Failed to restart containers."
    fi

}

########################################
# Stop Docker containers
########################################
stop_containers() {

    print_header "Stopping MySQL containers..."

if docker compose --env-file "$(get_env_file)" -f "$(get_compose_file)" stop; then
        success "Containers stopped successfully."
    else
        error_exit "Failed to stop containers."
    fi

}

########################################
# Remove containers and volumes
########################################
remove_containers_and_volumes() {

    print_header "Removing containers and volumes..."

    local container
    container="$(get_current_container)"

    info "Removing original server container: $container"

    if docker rm -f "$container"; then
        success "Container '$container' removed."
    else
        error_exit "Failed to remove container '$container'."
    fi

    # Remove the corresponding Docker volume.
    # The volume name is based on the physical container role.
    local volume

    if [[ "$container" == "$MASTER_CONTAINER" ]]; then
        volume="mysql-master-data"
    elif [[ "$container" == "$SLAVE_CONTAINER" ]]; then
        volume="mysql-slave-data"
    else
        error_exit "Unable to determine volume for container '$container'."
    fi

    if docker volume rm "$volume" >/dev/null 2>&1; then
        success "Volume '$volume' removed."
    else
        warning "Volume '$volume' was not found or could not be removed."
    fi

    {
        echo
        echo "================================================================================"
        echo
    } >> "$LOG_FILE"
}

########################################
# Rebuild everything
########################################
rebuild_containers() {

    print_header "Rebuilding Docker environment..."

    remove_containers_and_volumes

    build_images

    start_containers

    success "Docker environment rebuilt successfully."

}

########################################
# Show container status
########################################
show_container_status() {

    print_header "Container Status"

    if docker compose --env-file "$(get_env_file)" -f "$(get_compose_file)" ps; then
        success "Container status displayed."
    else
        error_exit "Failed to display container status."
    fi

}

## Get the current container based on the role ##
get_current_container() {

    case "$ROLE" in
        master)
            echo "$MASTER_CONTAINER"
            ;;

        slave)
            echo "$SLAVE_CONTAINER"
            ;;

        *)
            error_exit "Unable to determine current container for role '$ROLE'."
            ;;
    esac
}