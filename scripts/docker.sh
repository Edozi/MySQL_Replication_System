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

    if [[ "$ACTION" == "install" ]]; then
        case "$ROLE" in
            master)
                echo "docker-compose.master.yml"
                ;;
            slave)
                echo "docker-compose.slave.yml"
                ;;
            *)
                error_exit "Unable to determine Compose file for role '$ROLE'."
                ;;
        esac

        return
    fi

    local container
    container="$(get_current_container)"

    case "$container" in
        "$MASTER_CONTAINER")
            echo "docker-compose.master.yml"
            ;;

        "$SLAVE_CONTAINER")
            echo "docker-compose.slave.yml"
            ;;

        *)
            error_exit \
                "Unable to determine Compose file for container '$container'."
            ;;
    esac
}

########################################
# Build Docker images
########################################
build_images() {

    print_header "Building Docker images..."

    local compose_file
    compose_file="$(get_compose_file)"

    if docker compose \
        --env-file "$(get_env_file)" \
        -f "$compose_file" \
        build; then

        success "Docker images built successfully."
    else
        error_exit "Failed to build Docker images."
    fi
}


## Start Docker containers ##
start_containers() {

    print_header "Starting MySQL container..."

    if [[ "$ACTION" == "install" ]]; then

        if docker compose \
            --env-file "$(get_env_file)" \
            -f "$(get_compose_file)" \
            up -d; then

            success "MySQL container created and started successfully."
        else
            error_exit "Failed to create and start MySQL container."
        fi

        return
    fi

    local container
    container="$(get_current_container)"

    info "Current container: $container"

    if docker start "$container" >/dev/null 2>&1; then
        success "Container '$container' started successfully."
    else
        error_exit "Failed to start container '$container'."
    fi
}


## Restart Docker containers ##
restart_containers() {

    print_header "Restarting MySQL container..."

    local container
    container="$(get_current_container)"

    if [[ -z "$container" ]]; then
        error_exit "Unable to determine current container."
    fi

    info "Current container: $container"

    if docker restart "$container" >/dev/null 2>&1; then
        success "Container '$container' restarted successfully."
    else
        error_exit "Failed to restart container '$container'."
    fi
}


## Stop Docker containers ##
stop_containers() {

    print_header "Stopping MySQL container..."

    local container
    container="$(get_current_container)"

    if [[ -z "$container" ]]; then
        error_exit "Unable to determine current container."
    fi

    info "Current container: $container"

    if docker stop "$container" >/dev/null 2>&1; then
        success "Container '$container' stopped successfully."
    else
        error_exit "Failed to stop container '$container'."
    fi
}


## Remove containers and volumes ##
remove_containers_and_volumes() {

    print_header "Removing containers, volumes, and networks..."

    local container
    container="$(get_current_container)"

    if [[ -z "$container" ]]; then
        error_exit "Unable to determine current container."
    fi

    info "Original Server container: $container"


    ## Get resources attached to the current container ##
    ## BEFORE removing the container. ##


    local volumes
    local networks

    volumes=$(docker inspect "$container" \
        --format '{{range .Mounts}}{{if eq .Type "volume"}}{{.Name}}{{"\n"}}{{end}}{{end}}' \
        2>/dev/null)

    networks=$(docker inspect "$container" \
        --format '{{range $network, $_ := .NetworkSettings.Networks}}{{$network}}{{"\n"}}{{end}}' \
        2>/dev/null)


    ## Remove current container ##

    info "Removing container '$container'..."

    if docker rm -f "$container" >/dev/null 2>&1; then
        success "Container '$container' removed."
    else
        error_exit "Failed to remove container '$container'."
    fi


    ## Remove attached Docker volumes ##

    if [[ -n "$volumes" ]]; then

        while IFS= read -r volume; do

            [[ -z "$volume" ]] && continue

            info "Removing volume '$volume'..."

            if docker volume rm "$volume" >/dev/null 2>&1; then
                success "Volume '$volume' removed."
            else
                warning \
                    "Volume '$volume' could not be removed. It may still be in use."
            fi

        done <<< "$volumes"

    else
        info "No Docker volumes were attached to '$container'."
    fi


    ## Remove networks that are no longer in use ##

    if [[ -n "$networks" ]]; then

        while IFS= read -r network; do

            [[ -z "$network" ]] && continue

            # Check whether the network still exists.
            if ! docker network inspect "$network" >/dev/null 2>&1; then
                continue
            fi

            # Check whether another container is still attached.
            local attached_containers

            attached_containers=$(docker network inspect "$network" \
                --format '{{range .Containers}}{{.Name}}{{"\n"}}{{end}}' \
                2>/dev/null)

            if [[ -n "$attached_containers" ]]; then

                warning \
                    "Network '$network' is still in use by:"
                echo "$attached_containers"

                continue
            fi

            info "Removing network '$network'..."

            if docker network rm "$network" >/dev/null 2>&1; then
                success "Network '$network' removed."
            else
                warning \
                    "Network '$network' could not be removed."
            fi

        done <<< "$networks"

    else
        info "No Docker networks were attached to '$container'."
    fi

    ## Log result ##

    {
        echo
        echo "================================================================================"
        echo
    } >> "$LOG_FILE"

    success "Docker cleanup completed."
}

########################################
# Rebuild everything
########################################
rebuild_containers() {

    print_header "Rebuilding Docker environment..."

    local compose_file

    # Capture the Compose file before removing the container.
    compose_file="$(get_compose_file)"

    remove_containers_and_volumes

    if docker compose \
        --env-file "$(get_env_file)" \
        -f "$compose_file" \
        build; then

        success "Docker images built successfully."
    else
        error_exit "Failed to build Docker images."
    fi

    if docker compose \
        --env-file "$(get_env_file)" \
        -f "$compose_file" \
        up -d; then

        success "Containers created and started successfully."
    else
        error_exit "Failed to create and start containers."
    fi

    success "Docker environment rebuilt successfully."
}

########################################
# Show container status
########################################
show_container_status() {

    print_header "Container Status"

    local container
    container="$(get_current_container)"

    if [[ -z "$container" ]]; then
        error_exit "Unable to determine current container."
    fi

    info "Current container: $container"

    if docker ps -a \
        --filter "name=^${container}$" \
        --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"; then

        success "Container status displayed."
    else
        error_exit "Failed to display container status."
    fi
}
