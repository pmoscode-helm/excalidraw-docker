
// -----------------------------------------------------------------------------
// pmoscode/excalidraw: collaboration rooms on a self-hosted storage server
// (https://github.com/pmoscode-helm/excalidraw-storage-server-docker) instead
// of Firestore. Appended by patches/room-storage.mjs; uses only names that
// exist in firebase.ts of all supported Excalidraw versions.
//
// The placeholder is replaced at container start (APP_ROOM_STORAGE_URL, see
// hack_it.sh). While it is still there, rooms are stored in Firestore.
// -----------------------------------------------------------------------------

const ROOM_STORAGE_URL: string = "__EXCALIDRAW_ROOM_STORAGE_URL__";
const ROOM_STORAGE_IV_BYTES = 12;
const ROOM_STORAGE_MAX_RETRIES = 5;

const isRoomStorageEnabled = () =>
  !ROOM_STORAGE_URL.startsWith("__EXCALIDRAW_ROOM");

const getRoomStorageURL = (roomId: string) =>
  `${ROOM_STORAGE_URL.replace(/\/*$/, "/")}${encodeURIComponent(roomId)}`;

// the same options as loadFromFirebase uses (ignored by older versions)
const ROOM_STORAGE_LOAD_OPTS = {
  deleteInvisibleElements: true,
} as unknown as Parameters<typeof restoreElements>[2];

type RoomStorageScene = {
  elements: readonly ExcalidrawElement[];
  etag: string;
};

const fetchRoomScene = async (
  roomId: string,
  roomKey: string,
): Promise<RoomStorageScene | null> => {
  const response = await fetch(getRoomStorageURL(roomId), {
    cache: "no-store",
  });
  if (response.status === 404) {
    return null;
  }
  if (!response.ok) {
    throw new Error(`Loading the room failed (${response.status})`);
  }
  const etag = response.headers.get("ETag");
  if (!etag) {
    throw new Error("The room storage sent no ETag");
  }

  // body: iv + ciphertext
  const buffer = await response.arrayBuffer();
  const iv = new Uint8Array(buffer.slice(0, ROOM_STORAGE_IV_BYTES));
  const ciphertext = new Uint8Array(buffer.slice(ROOM_STORAGE_IV_BYTES));
  const decrypted = await decryptData(iv, ciphertext, roomKey);
  const elements = JSON.parse(
    new TextDecoder("utf-8").decode(new Uint8Array(decrypted)),
  );
  return { elements, etag };
};

const saveToRoomStorage: typeof saveToFirestore = async (
  portal,
  elements,
  appState,
) => {
  const { roomId, roomKey, socket } = portal;
  if (
    // bail if no room exists as there's nothing we can do at this point
    !roomId ||
    !roomKey ||
    !socket ||
    isSavedToFirebase(portal, elements)
  ) {
    return null;
  }

  // like the Firestore transaction: read, merge, write if nobody else
  // saved in between, otherwise start over
  for (let attempt = 0; ; attempt++) {
    const stored = await fetchRoomScene(roomId, roomKey);

    const sceneElements = stored
      ? getSyncableElements(
          reconcileElements(
            elements,
            getSyncableElements(
              restoreElements(stored.elements, null),
            ) as OrderedExcalidrawElement[] as RemoteExcalidrawElement[],
            appState,
          ),
        )
      : elements;

    const { ciphertext, iv } = await encryptElements(roomKey, sceneElements);
    const body = new Uint8Array(iv.byteLength + ciphertext.byteLength);
    body.set(iv, 0);
    body.set(new Uint8Array(ciphertext), iv.byteLength);

    const response = await fetch(getRoomStorageURL(roomId), {
      method: "PUT",
      headers: stored ? { "If-Match": stored.etag } : { "If-None-Match": "*" },
      body,
    });

    if (response.status === 412 && attempt < ROOM_STORAGE_MAX_RETRIES) {
      await new Promise((resolve) =>
        setTimeout(resolve, 100 * 2 ** attempt + Math.random() * 100),
      );
      continue;
    }
    if (!response.ok) {
      throw new Error(`Saving the room failed (${response.status})`);
    }

    // a copy of what was stored, as `sceneElements` could be mutated in the meantime
    const storedElements = getSyncableElements(
      restoreElements(JSON.parse(JSON.stringify(sceneElements)), null),
    );

    FirebaseSceneVersionCache.set(socket, storedElements);

    return storedElements as unknown as Awaited<
      ReturnType<typeof saveToFirestore>
    >;
  }
};

const loadFromRoomStorage: typeof loadFromFirestore = async (
  roomId,
  roomKey,
  socket,
) => {
  const stored = await fetchRoomScene(roomId, roomKey);
  if (!stored) {
    return null;
  }
  const elements = getSyncableElements(
    restoreElements(stored.elements, null, ROOM_STORAGE_LOAD_OPTS),
  );

  if (socket) {
    FirebaseSceneVersionCache.set(socket, elements);
  }

  return elements;
};

export const saveToFirebase: typeof saveToFirestore = (...args) =>
  isRoomStorageEnabled()
    ? saveToRoomStorage(...args)
    : saveToFirestore(...args);

export const loadFromFirebase: typeof loadFromFirestore = (...args) =>
  isRoomStorageEnabled()
    ? loadFromRoomStorage(...args)
    : loadFromFirestore(...args);
