#!/bin/bash
# Author: Roman Lapin <lampus.lapin@gmail.com>
# Purpose: Install VS Code Server needed for Remote-SSH feature to remote server without Internet access
# Tested only with VS Code version 1.107.0 Linux x64
# Dependencies: curl scp ssh
# Limitations:
# 1. Only Linux x64 supported
# 2. Directory /home/<REMOTE_USER>/.vscode-server should exist on the remote host

set -e # Exit on any error

# Return locally installed VS Code git revision
get_vscode_commit_id() {
    code --version | grep -o '^[a-f0-9]\{40\}$'
}

# Downloads vscode-cli and vscode-server for requested commit_id to current directory
download_artifacts() {
    local commit_id=$1

    echo "Downloading vscode-cli..."
    curl -L -o "vscode-cli-${commit_id}.tar.gz" "https://update.code.visualstudio.com/commit:${commit_id}/cli-alpine-x64/stable"

    echo "Downloading vscode-server-linux..."
    curl -L -o "vscode-server-linux-${commit_id}-x64.tar.gz" "https://update.code.visualstudio.com/commit:${commit_id}/server-linux-x64/stable"
}

# Uploads artifacts on remote server via scp
upload_artifacts() {
    local commit_id=$1
    local remote_user=$2
    local remote_host=$3

    scp "vscode-cli-${commit_id}.tar.gz" "vscode-server-linux-${commit_id}-x64.tar.gz" ${remote_user}@${remote_host}:/home/${remote_user}/.vscode-server 
}

# Installs vscode-cli and vscode-server on the remote host via ssh
install_artifacts() {
    local commit_id=$1
    local remote_user=$2
    local remote_host=$3
    
    ssh ${remote_user}@${remote_host} "cd /home/${remote_user}/.vscode-server && \
        tar -xf vscode-cli-${commit_id}.tar.gz --transform=s/code/code-${commit_id}/ && \
        mkdir -p cli/servers/Stable-${commit_id}/server && \
        tar -xf vscode-server-linux-${commit_id}-x64.tar.gz -C cli/servers/Stable-${commit_id}/server/ --strip-components=1"
}


print_usage() {
    echo -e "Usage: $0 [-c <VSCODE_COMMIT_ID>] [-u <REMOTE_USER>] -H <REMOTE_HOST>"
    echo -e ""
    echo -e "Options:"
    echo -e "\t-c <VSCODE_COMMIT_ID>\tSet VS Code commit id manually. Default: try to detect commit id for installed version automatically"
    echo -e "\t-d\t\t\tDownload only mode. Downloads vscode-cli and vscode-server to current directory"
    echo -e "\t-h\t\t\tDisplay this help and exit"
    echo -e "\t-u <REMOTE_USER>\tSet user name for remote server. Default: use local user name"
    echo -e "\t-H <REMOTE_HOST>\tSet host name for remote server. REQUIRED! (if not download-only mode is used)"
}

main() {
    commit_id=""
    remote_user=""
    remote_host=""
    download_only=0


    while getopts "c:du:H:h" opt; do
        case $opt in
            c)
                commit_id="$OPTARG" # OPTARG holds the option's argument
                ;;
            d)
                download_only=1
                ;;
            h)
                print_usage
                exit 0
                ;;
            u)
                remote_user="$OPTARG" # OPTARG holds the option's argument
                ;;
            H)
                remote_host="$OPTARG"
                ;;
            :)
                # Handle missing arguments (e.g., ./script.sh -u)
                echo "Error: Option -$OPTARG requires an argument." >&2
                exit 1
                ;;
            \?)
                # Handle invalid options (e.g., ./script.sh -z)
                echo "Error: Invalid option: -$OPTARG" >&2
                exit 1
                ;;
            *)
                print_usage
                exit 1
                ;;
        esac
    done

    if [ -z "${remote_user}" ]; then
        remote_user=$USER
    fi

    if [ ${download_only} -ne 1 -a -z "${remote_host}" ]; then
        print_usage
        exit 1
    fi

    if [ -z "${commit_id}" ]; then
        echo "Trying to determine VS Code commit id automatically..."
        commit_id=$(get_vscode_commit_id)
        echo "Detected commit id: ${commit_id}"
    fi

    download_artifacts ${commit_id}
    if [ ${download_only} -eq 1 ]; then
        exit 0
    fi
    upload_artifacts ${commit_id} ${remote_user} ${remote_host}
    install_artifacts ${commit_id} ${remote_user} ${remote_host}
}

main $@
