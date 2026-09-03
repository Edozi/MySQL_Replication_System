#!/bin/bash

source scripts/utils.sh
source scripts/validation.sh
source scripts/docker.sh
source scripts/mysql.sh
source scripts/replication.sh

## Global Variables ##
MASTER_CONTAINER="mysql-master"
SLAVE_CONTAINER="mysql-slave"
readonly OPERATION_ID="$(date '+%Y%m%d-%H%M%S')"
LOG_FILE="./logs/mysql_replication_audit.log"
ENV_FILE=".env"
ROLE_CONFIG_FILE="./config/role.cnf"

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

    apply_role_state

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

## Workflow to promote slave to master ##
promote_workflow() {

    validate_promote

    confirm_promotion

    stop_replication

    disable_read_only

    promote_slave

    update_environment_after_promotion

    show_promotion_information

    success "Slave promoted to master."
}

## Replication workflow on the new master after promotion ##
create_replication_workflow() {

    validate_create_replication

    create_replication

    update_environment_after_replication

    log_action "SUCCESS" \
        "Replication client created successfully for slave host $SLAVE_HOST."
}

## Workflow to rejoin former master as slave ##
rejoin_workflow() {

    validate_rejoin

    confirm_rejoin

    enable_read_only

    configure_replication

    start_replication

    verify_replication

    update_environment_after_rejoin

    log_action "SUCCESS" \
        "Former master successfully rejoined as slave."
}


# Main ##
main() {

    create_log_file

    # Parse CLI arguments first so we know the action.
    parse_arguments "$@"

    [[ -z "$ACTION" ]] && error_exit "--action is required."
    [[ -z "$ROLE" ]] && error_exit "--role is required."

    # Existing installations use their environment as the baseline.
    if [[ "$ACTION" != "install" ]]; then
        load_environment
    fi

    # Apply CLI arguments again as the final override layer.
    parse_arguments "$@"


    case "$ACTION" in

        install)
            install_workflow
            ;;

        build)
            validate_current_role
            check_docker
            wait_for_docker
            build_images
            ;;

        start)
            validate_current_role
            check_docker
            wait_for_docker
            start_containers
            wait_for_mysql
            apply_role_state
            ;;

        stop)
            validate_current_role
            stop_containers
            ;;

        restart)
            validate_current_role
            restart_containers
            wait_for_mysql
            apply_role_state
            ;;

        status)
            validate_current_role
            show_container_status
            ;;

        remove)
            validate_current_role
            remove_containers_and_volumes
            ;;

        rebuild)
            validate_current_role
            check_docker
            wait_for_docker
            rebuild_containers
            wait_for_mysql
            apply_role_state
            ;;

        change-roleto-master)
            validate_current_role
            promote_workflow
            ;;

        login)
            validate_current_role
            login_mysql
            ;;

        create-replication)
            validate_current_role
            create_replication_workflow
            ;;

        rejoin)
            validate_current_role
            rejoin_workflow
            ;;

        *)
            error_exit "Unknown action '$ACTION'. Valid actions are : install, build, start, stop, restart, status, remove, rebuild, change-roleto-master, login, create-replication, rejoin."
            ;;

    esac

}

main "$@"