function postgres-db -d "PostgreSQL database operations: create, drop, export, import, list, connect"
    set -l POSTGRES_USER postgres
    set -l POSTGRES_DB postgres

    function _postgres_container_id
        docker ps -q --filter "name=postgres"
    end

    function _check_container
        if test -n "$argv[1]"
            set container_id (docker inspect --format '{{if .State.Running}}{{.Id}}{{end}}' "$argv[1]" 2>/dev/null)
        else
            set container_id (_postgres_container_id)
            if test (count $container_id) -gt 1
                echo "Error: Multiple PostgreSQL containers found. Select one with --container." >&2
                return 1
            end
        end

        if test -z "$container_id"
            if test -n "$argv[1]"
                echo "Error: PostgreSQL container '$argv[1]' was not found or is not running." >&2
            else
                echo "Error: No PostgreSQL container found. Make sure a PostgreSQL container is running." >&2
            end
            return 1
        end
        echo $container_id
    end

    function _show_usage
        echo "Usage: postgres-db [options] <command> [arguments]"
        echo ""
        echo "Options:"
        echo "  -c, --container <name-or-id> - Use a specific PostgreSQL container"
        echo "  -r, --role <name>            - SET ROLE during import (default: configured user)"
        echo "  --no-owner                   - Export without ownership statements"
        echo ""
        echo "Commands:"
        echo "  create <db_name>           - Create a new database"
        echo "  drop <db_name>             - Drop a database"
        echo "  export <db_name> [file]    - Export database to gzipped SQL (default: <db_name>.sql.gz)"
        echo "  import <file> <db_name>    - Import SQL (supports .sql and .sql.gz)"
        echo "  list                       - List all databases"
        echo "  connect [db_name]          - Connect to database (default: postgres)"
        echo "  exec <sql_command>         - Execute SQL command"
        echo ""
        echo "Examples:"
        echo "  postgres-db create myapp"
        echo "  postgres-db drop myapp"
        echo "  postgres-db export myapp"
        echo "  postgres-db --container pk-postgres-1 export myapp"
        echo "  postgres-db export myapp --no-owner"
        echo "  postgres-db import myapp.sql.gz myapp --role app"
        echo "  postgres-db list"
        echo "  postgres-db connect myapp"
        echo "  postgres-db exec 'SELECT version();'"
    end

    # Collect every occurrence so conflicting targets cannot silently override each other.
    argparse 'c/container=+' 'r/role=+' no-owner -- $argv; or return 1
    if set -q _flag_container
        if test (count $_flag_container) -ne 1; or string match -qr '^(-|[[:space:]]*$)' -- "$_flag_container"
            echo "Error: Specify a single non-empty container name or ID." >&2
            return 1
        end
    end
    if set -q _flag_role
        if test "$argv[1]" != import; or test (count $_flag_role) -ne 1; or string match -qr '^(-|[[:space:]]*$)' -- "$_flag_role"
            echo "Error: Specify a single non-empty --role for import only." >&2
            return 1
        end
    end
    if set -q _flag_no_owner; and test "$argv[1]" != export
        echo "Error: --no-owner is only valid for export." >&2
        return 1
    end

    if test (count $argv) -eq 0
        _show_usage
        return 1
    end

    set command $argv[1]

    if not contains -- $command create drop export import list connect exec
        echo "Error: Unknown command '$command'"
        _show_usage
        return 1
    end

    set container_id (_check_container "$_flag_container")
    or return 1

    set -l configured_user (docker exec $container_id printenv POSTGRES_USER 2>/dev/null)
    if test -n "$configured_user"
        set POSTGRES_USER $configured_user
    end

    set -l configured_db (docker exec $container_id printenv POSTGRES_DB 2>/dev/null)
    if test -n "$configured_db"
        set POSTGRES_DB $configured_db
    else
        set POSTGRES_DB $POSTGRES_USER
    end

    switch $command
        case create
            if test (count $argv) -lt 2
                echo "Error: Database name required for create command"
                _show_usage
                return 1
            end

            set db_name $argv[2]
            echo "Creating database '$db_name'..."
            docker exec $container_id psql -U $POSTGRES_USER -d $POSTGRES_DB -c "CREATE DATABASE \"$db_name\";"

            if test $status -eq 0
                echo "Database '$db_name' created successfully."
                return 0
            else
                echo "Failed to create database '$db_name'."
                return 1
            end

        case drop
            if test (count $argv) -lt 2
                echo "Error: Database name required for drop command"
                _show_usage
                return 1
            end

            set db_name $argv[2]
            echo "Dropping database '$db_name'..."
            docker exec $container_id psql -U $POSTGRES_USER -d $POSTGRES_DB -c "DROP DATABASE IF EXISTS \"$db_name\";"

            if test $status -eq 0
                echo "Database '$db_name' dropped successfully."
                return 0
            else
                echo "Failed to drop database '$db_name'."
                return 1
            end

        case export
            if test (count $argv) -lt 2
                echo "Error: Database name required for export command"
                _show_usage
                return 1
            end

            set db_name $argv[2]
            set output_file $argv[3]

            if test -z "$output_file"
                set output_file "$db_name.sql.gz"
            end

            if test -d "$output_file"
                echo "Error: '$output_file' is a directory." >&2
                return 1
            end

            echo "Exporting database '$db_name' to '$output_file'..."
            set -l dump_options --clean --if-exists
            set -q _flag_no_owner; and set -a dump_options --no-owner
            # Keep any previous backup intact until the whole pipeline succeeds.
            set -l pending (mktemp "$output_file.tmp.XXXXXX"); or return 1
            docker exec $container_id pg_dump -U $POSTGRES_USER -d $db_name $dump_options | gzip -c >"$pending"
            set -l results $pipestatus

            if test $results[1] -eq 0; and test $results[2] -eq 0; and mv -f -- "$pending" "$output_file"
                echo "Database '$db_name' exported successfully to '$output_file'."
                return 0
            else
                rm -f -- "$pending"
                echo "Failed to export database '$db_name'." >&2
                return 1
            end

        case import
            if test (count $argv) -lt 3
                echo "Error: Both SQL file and database name required for import command"
                _show_usage
                return 1
            end

            set sql_file $argv[2]
            set db_name $argv[3]

            if not test -f "$sql_file"
                echo "Error: File '$sql_file' not found."
                return 1
            end

            # Finish reading before touching the database: psql can commit a valid
            # SQL prefix if a pipe producer fails mid-stream.
            set -l staged_sql (mktemp); or return 1
            if string match -qr '\.gz$' -- "$sql_file"
                gunzip -c <"$sql_file" >"$staged_sql"
            else
                cat <"$sql_file" >"$staged_sql"
            end
            if test $status -ne 0
                rm -f -- "$staged_sql"
                echo "Error: Could not read backup '$sql_file'." >&2
                return 1
            end

            set -l restore_options -X -v ON_ERROR_STOP=1 -1
            set -l owner ""
            if set -q _flag_role
                # SET ROLE also supports NOLOGIN owners.
                set -l role (string replace -a '"' '""' -- "$_flag_role")
                set -a restore_options -c "SET ROLE \"$role\";"
                set owner " OWNER \"$role\""
            end

            echo "Creating database '$db_name' if it doesn't exist..."
            set -l db_identifier (string replace -a '"' '""' -- "$db_name")
            docker exec $container_id psql -X -U $POSTGRES_USER -d $POSTGRES_DB -c "CREATE DATABASE \"$db_identifier\"$owner;" 2>/dev/null

            echo "Importing '$sql_file' into database '$db_name'..."
            begin
                # Unlink the private copy once stdin is open.
                rm -f -- "$staged_sql"
                docker exec -i $container_id psql -U $POSTGRES_USER -d $db_name $restore_options -f -
            end <"$staged_sql"
            if test $status -eq 0
                echo "Database '$db_name' imported successfully from '$sql_file'."
                return 0
            else
                echo "Failed to import database '$db_name'."
                return 1
            end

        case list
            echo "Listing all databases..."
            docker exec $container_id psql -U $POSTGRES_USER -d $POSTGRES_DB -c "\l"

        case connect
            set db_name $argv[2]

            if test -z "$db_name"
                set db_name $POSTGRES_DB
            end

            echo "Connecting to database '$db_name'..."
            docker exec -it $container_id psql -U $POSTGRES_USER -d $db_name

        case exec
            if test (count $argv) -lt 2
                echo "Error: SQL command required for exec command"
                _show_usage
                return 1
            end

            set sql_command $argv[2]
            echo "Executing SQL command..."
            docker exec $container_id psql -U $POSTGRES_USER -d $POSTGRES_DB -c "$sql_command"

        case '*'
            echo "Error: Unknown command '$command'"
            _show_usage
            return 1
    end
end
