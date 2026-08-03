#!/bin/bash

source scripts/utils.sh
source scripts/validation.sh
source scripts/docker.sh
source scripts/mysql.sh
source scripts/replication.sh


# Install workflow ##
install_workflow() {

    validate_install_inputs

    select_config_file

    generate_env

    check_docker

    wait_for_docker

    build_images

    start_containers

    wait_for_mysql

    if [[ "$ROLE" == "master" ]]; then
        configure_master
        show_master_information
    else
        configure_slave
        verify_replication
    fi

    success "Installation completed successfully."

}

# Main ##
main() {

    parse_arguments "$@"

    # Default action
    [[ -z "$ACTION" ]] && ACTION="install"

    # Validate only what every action needs
    validate_common_inputs

    case "$ACTION" in

        install)
            install_workflow
            ;;

        build)
            check_docker
            wait_for_docker
            build_images
            ;;

        start)
            check_docker
            wait_for_docker
            start_containers
            ;;

        stop)
            stop_containers
            ;;

        restart)
            restart_containers
            ;;

        status)
            show_container_status
            ;;

        remove)
            remove_containers_and_volumes
            ;;

        rebuild)
            check_docker
            wait_for_docker
            rebuild_containers
            ;;

        *)
            error_exit "Unknown action '$ACTION'."
            ;;

    esac

}

main "$@"