#!/bin/bash

source scripts/utils.sh
source scripts/validation.sh
source scripts/docker.sh
source scripts/mysql.sh
source scripts/replication.sh

## Global Container names ##
MASTER_CONTAINER="mysql-master"
SLAVE_CONTAINER="mysql-slave"
readonly OPERATION_ID="$(date '+%Y%m%d-%H%M%S')"
LOG_FILE="./logs/mysql_replication_audit.log"
MASTER_ENV_FILE=".env.master"
SLAVE_ENV_FILE=".env.slave"

# Install workflow ##
install_workflow() {

    validate_install_inputs

    select_config_file

    generate_env 

    initialize_installation_log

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
    fi

    echo "Operation Result : SUCCESS" >> "$LOG_FILE"
    echo "================================================================================" >> "$LOG_FILE"
    echo >> "$LOG_FILE"

    success "Installation completed successfully."

}

# Main ##
main() {

    create_log_file

    parse_arguments "$@"

    [[ -z "$ACTION" ]] && error_exit "--action is required."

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
            error_exit "Unknown action '$ACTION'. Valid actions are : install, build, start, stop, restart, status, remove, rebuild."
            ;;

    esac

}

main "$@"