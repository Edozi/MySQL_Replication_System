#!/bin/bash


## Display script usage ##
usage() {

cat <<EOF

Usage:
    --- (Installation Processes) ---
    Master:
    ./install.sh 
    --role master 
    --mysql-version 8.0 
    --root-password root123 
    --master-host 192.168.x.xxx 
    --replication-user repl 
    --replication-password replpass

    Slave:
    ./install.sh 
    --role slave 
    --mysql-version 8.0 
    --root-password root123 
    --master-host 192.168.x.xxx 
    --replication-user repluser
    --replication-password replpassword

    Optional:
    --config-file <path>
    --app-user <username>
    --app-password <password>

    --- (Management Processes) ---
./install.sh --role master --action build
./install.sh --role master --action start
./install.sh --role master --action stop
./install.sh --role master --action restart
./install.sh --role master --action status
./install.sh --role master --action remove
./install.sh --role master --action rebuild

EOF

}


## Parse command-line arguments ##
parse_arguments() {

    if [[ $# -eq 0 ]]; then
        usage
        error_exit "No arguments were provided."
    fi

    while [[ $# -gt 0 ]]; do

        case "$1" in

            --role)
                ROLE="$2"
                shift 2
                ;;

            --action)
                ACTION="$2"
                shift 2
                ;;

            --mysql-version)
                MYSQL_VERSION="$2"
                shift 2
                ;;

            --root-password)
                MYSQL_ROOT_PASSWORD="$2"
                shift 2
                ;;

            --replication-user)
                REPLICATION_USER="$2"
                shift 2
                ;;

            --replication-password)
                REPLICATION_PASSWORD="$2"
                shift 2
                ;;

            --master-host)
                MASTER_HOST="$2"
                shift 2
                ;;

            --config-file)
                CONFIG_FILE="$2"
                shift 2
                ;;

            --app-user)
                APP_USER="$2"
                shift 2
                ;;

            --app-password)
                APP_PASSWORD="$2"
                shift 2
                ;;

            -h|--help)
                usage
                exit 0
                ;;

            *)
                usage
                error_exit "Unknown argument: $1"
                ;;

        esac

    done

}


## Validate required fields ##
validate_required_fields() {

    [[ -z "$ROLE" ]] && error_exit "Role is required."

    [[ -z "$MYSQL_VERSION" ]] && \
        error_exit "MySQL version is required."

    [[ -z "$MYSQL_ROOT_PASSWORD" ]] && \
        error_exit "Root password is required."

    [[ -z "$MASTER_HOST" ]] && \
            error_exit "Master host is required."

}


## Validate role ##
validate_role() {

    case "$ROLE" in
        master|slave)
            ;;
        *)
            error_exit "Role must be 'master' or 'slave'."
            ;;
    esac

}


## Validate MySQL version ##
validate_mysql_version() {

    case "$MYSQL_VERSION" in
        8.0*)
            ;;
        8.4*)
            ;;
        *)
            error_exit "Supported versions are 8.0.x and 8.4.x"
            ;;
    esac

}


## Validate role-specific options ##
validate_role_options() {

    if [[ "$ROLE" == "master" ]]; then

        [[ -z "$REPLICATION_USER" ]] && \
            error_exit "Replication user is required."

        [[ -z "$REPLICATION_PASSWORD" ]] && \
            error_exit "Replication password is required."

    fi

    if [[ "$ROLE" == "slave" ]]; then

        [[ -z "$REPLICATION_USER" ]] && \
            error_exit "Replication user is required."

        [[ -z "$REPLICATION_PASSWORD" ]] && \
            error_exit "Replication password is required."

    fi

}


## Validate optional application user ##
validate_optional_user() {

    if [[ -n "$APP_USER" && -z "$APP_PASSWORD" ]]; then
        error_exit "Application password is required."
    fi

    if [[ -z "$APP_USER" && -n "$APP_PASSWORD" ]]; then
        error_exit "Application user is required."
    fi

}


## Validate custom configuration file ##
validate_config_file() {

    if [[ -n "$CONFIG_FILE" && ! -f "$CONFIG_FILE" ]]; then
        error_exit "Configuration file '$CONFIG_FILE' does not exist."
    fi

}


# Prepare MySQL configuration ##
prepare_config_file() {

    local default_file
    local active_file

    if [[ "$ROLE" == "master" ]]; then
        default_file="master/default.cnf"
        active_file="master/active.cnf"
    else
        default_file="slave/default.cnf"
        active_file="slave/active.cnf"
    fi

    if [[ -n "$CONFIG_FILE" ]]; then

        info "Using custom MySQL configuration."

        cp "$CONFIG_FILE" "$active_file" \
            || error_exit "Failed to copy custom configuration."

    else

        info "Using default MySQL configuration."

        cp "$default_file" "$active_file" \
            || error_exit "Failed to prepare default configuration."

    fi

}

## Validate common inputs for all actions ##
validate_common_inputs() {

    [[ -z "$ROLE" ]] && \
        error_exit "Role is required."

    if [[ "$ROLE" != "master" && "$ROLE" != "slave" ]]; then
        error_exit "Role must be either 'master' or 'slave'."
    fi

}

## Run all validations ##
validate_install_inputs() {

    validate_required_fields

    validate_role

    validate_mysql_version

    validate_role_options

    validate_optional_user

    validate_config_file

}


## Generate .env file ##
generate_env() {

    info "Generating .env file..."

    local env_file

    if [[ "$ROLE" == "master" ]]; then
        env_file=".env.master"
    else
        env_file=".env.slave"
    fi

cat > "$env_file" <<EOF
MYSQL_VERSION=$MYSQL_VERSION
MYSQL_ROOT_PASSWORD=$MYSQL_ROOT_PASSWORD
MYSQL_ROLE=$ROLE
REPLICATION_USER=$REPLICATION_USER
REPLICATION_PASSWORD=$REPLICATION_PASSWORD
MASTER_HOST=$MASTER_HOST
APP_USER=$APP_USER
APP_PASSWORD=$APP_PASSWORD
CONFIG_FILE=$CONFIG_FILE
EOF

    success ".env file generated successfully."

}