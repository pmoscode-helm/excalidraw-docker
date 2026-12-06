#!/bin/sh
# vim:sw=4:ts=4:et

# Replaces backend URLs that are hard coded into the built Excalidraw bundle.
#
#   APP_WS_OLD_SERVER_URL / APP_WS_NEW_SERVER_URL
#       collaboration (websocket) server
#   APP_BACKEND_V2_OLD_URL / APP_BACKEND_V2_NEW_URL
#       share link storage (e.g. pmoscode/excalidraw-storage-server);
#       only replaced if APP_BACKEND_V2_NEW_URL is set

set -e

HTML_DIR=/usr/share/nginx/html

replace_url() {
    OLD="$1"
    NEW="$2"

    if [ -z "$OLD" ] || [ -z "$NEW" ] || [ "$OLD" = "$NEW" ]; then
        return 0
    fi

    echo "Replacing '$OLD' with '$NEW'"
    grep -rlF "$OLD" "$HTML_DIR" | while read -r FILE
    do
        echo "Processing $(realpath "$FILE")"
        sed 's#'"$OLD"'#'"$NEW"'#g' -i "$FILE"
    done
}

replace_url "$APP_WS_OLD_SERVER_URL" "$APP_WS_NEW_SERVER_URL"
replace_url "$APP_BACKEND_V2_OLD_URL" "$APP_BACKEND_V2_NEW_URL"
