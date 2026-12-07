#!/bin/sh
# vim:sw=4:ts=4:et

# Replaces backend URLs that are hard coded into the built Excalidraw bundle.
#
#   APP_WS_OLD_SERVER_URL / APP_WS_NEW_SERVER_URL
#       collaboration (websocket) server
#   APP_BACKEND_V2_OLD_URL / APP_BACKEND_V2_NEW_URL
#       share link storage (e.g. pmoscode/excalidraw-storage-server);
#       only replaced if APP_BACKEND_V2_NEW_URL is set
#   APP_FIREBASE_STORAGE_OLD_HOST / APP_FIREBASE_STORAGE_NEW_HOST
#       host of the file storage for images in share links and rooms
#       (e.g. pmoscode/excalidraw-storage-server); only host[:port], the
#       Firebase SDK always uses https; only replaced if the new host is set
#   APP_ROOM_STORAGE_PLACEHOLDER / APP_ROOM_STORAGE_URL
#       storage for scenes of collaboration rooms (e.g. "/api/v2/rooms/" on
#       pmoscode/excalidraw-storage-server); unset keeps Firestore

set -e

HTML_DIR=/usr/share/nginx/html

replace_url() {
    OLD="$1"
    NEW="$2"

    if [ -z "$OLD" ] || [ -z "$NEW" ] || [ "$OLD" = "$NEW" ]; then
        return 0
    fi

    # match OLD literally and keep NEW literally in sed
    OLD_RE=$(printf '%s' "$OLD" | sed 's/[][\\.*^$#]/\\&/g')
    NEW_RE=$(printf '%s' "$NEW" | sed 's/[\\&#]/\\&/g')

    echo "Replacing '$OLD' with '$NEW'"
    grep -rlF "$OLD" "$HTML_DIR" | while read -r FILE
    do
        echo "Processing $(realpath "$FILE")"
        sed 's#'"$OLD_RE"'#'"$NEW_RE"'#g' -i "$FILE"
    done
}

replace_url "$APP_WS_OLD_SERVER_URL" "$APP_WS_NEW_SERVER_URL"
replace_url "$APP_BACKEND_V2_OLD_URL" "$APP_BACKEND_V2_NEW_URL"
replace_url "$APP_FIREBASE_STORAGE_OLD_HOST" "$APP_FIREBASE_STORAGE_NEW_HOST"
replace_url "$APP_ROOM_STORAGE_PLACEHOLDER" "$APP_ROOM_STORAGE_URL"
