const DB_VERSION = 7;
const STORES = ['settings', 'choices', 'disabled_choices', 'random_choices', 'choice_impacts', 'character_states'];

// Rust selects the namespace after validating the deployment and before launching
// the router. A later navigation must never redirect pending saves to another DB.
let dbName;
export function configurePlayerStorage(name) {
    if (!name || (dbName && name !== dbName)) {
        throw new Error('Invalid player storage namespace');
    }
    dbName = name;
}

function openDB() {
    return new Promise((resolve, reject) => {
        if (!dbName) throw new Error('Player storage has not been configured');
        const request = indexedDB.open(dbName, DB_VERSION);
        let blocked = false;
        request.onblocked = () => {
            blocked = true;
            reject(new Error('Close older Ifecaro tabs and retry the database upgrade'));
        };
        request.onupgradeneeded = () => {
            // An IDB open request cannot be cancelled. Do not upgrade later on
            // behalf of an operation that has already reported failure.
            if (blocked) {
                request.transaction.abort();
                return;
            }
            const db = request.result;
            for (const name of STORES) {
                if (!db.objectStoreNames.contains(name)) db.createObjectStore(name);
            }
        };
        request.onerror = () => reject(request.error);
        request.onsuccess = () => {
            const db = request.result;
            if (blocked) {
                db.close();
                return;
            }
            db.onversionchange = () => db.close();
            resolve(db);
        };
    });
}

// Queue requests synchronously and wait for the whole transaction to commit.
// Closing a connection lets already queued transactions finish.
async function transact(stores, mode, run) {
    const db = await openDB();
    try {
        return await new Promise((resolve, reject) => {
            const tx = db.transaction(stores, mode);
            tx.onabort = () => reject(tx.error || new Error('IndexedDB transaction aborted'));
            try {
                const request = run(tx);
                tx.oncomplete = () => resolve(request?.result);
            } catch (error) {
                tx.abort();
                reject(error);
            }
        });
    } finally {
        db.close();
    }
}

function read(store, key) {
    return transact(store, 'readonly', tx => tx.objectStore(store).get(key));
}

function write(store, key, value) {
    return transact(store, 'readwrite', tx => {
        tx.objectStore(store).put(value, key);
    });
}

function appendUnique(storeName, key, item) {
    return transact(storeName, 'readwrite', tx => {
        const store = tx.objectStore(storeName);
        const request = store.get(key);
        request.onsuccess = () => {
            const items = Array.isArray(request.result) ? request.result : [];
            if (!items.includes(item)) store.put([...items, item], key);
        };
    });
}

function clearStores(stores) {
    return transact(stores, 'readwrite', tx => {
        for (const name of stores) tx.objectStore(name).clear();
    });
}

// These setters have synchronous wasm-bindgen callers. Handle failures even
// when the caller does not await the returned promise.
export function setSettingToIndexedDB(key, value) {
    return write('settings', key, String(value)).catch(error => {
        console.error('[IndexedDB] Could not save setting', error);
    });
}

export function getSettingsFromIndexedDB(callback) {
    const entries = [];
    return transact('settings', 'readonly', tx => {
        const request = tx.objectStore('settings').openCursor();
        request.onsuccess = () => {
            const cursor = request.result;
            if (!cursor) return;
            entries.push([cursor.key, cursor.value]);
            cursor.continue();
        };
    }).then(() => callback(Object.fromEntries(entries)), error => {
        console.error('[IndexedDB] Could not read settings', error);
        callback({ __indexeddb_error: 'Failed to read settings from IndexedDB' });
    });
}

export function setChoiceToIndexedDB(chapterId, paragraphId) {
    return appendUnique('choices', chapterId, paragraphId);
}

export function setChoicesToIndexedDB(chapterId, idsArray) {
    return write('choices', chapterId, idsArray);
}

export async function getChoiceFromIndexedDB(chapterId) {
    const ids = await read('choices', chapterId);
    return Array.isArray(ids) ? ids : [];
}

export function setDisabledChoiceToIndexedDB(paragraphId, choiceIndex) {
    return appendUnique('disabled_choices', paragraphId, choiceIndex);
}

export async function getDisabledChoicesFromIndexedDB(paragraphId) {
    const indices = await read('disabled_choices', paragraphId);
    return Array.isArray(indices) ? indices : [];
}

export function clearDisabledChoicesForParagraph(paragraphId) {
    return transact('disabled_choices', 'readwrite', tx => {
        tx.objectStore('disabled_choices').delete(paragraphId);
    });
}

export function setChoiceImpactsToIndexedDB(paragraphId, choiceIndex, impactsJson) {
    return write('choice_impacts', `${paragraphId}:${choiceIndex}`, impactsJson);
}

export async function getChoiceImpactsFromIndexedDB(paragraphId, choiceIndex) {
    return (await read('choice_impacts', `${paragraphId}:${choiceIndex}`)) ?? null;
}

// Use one read-write transaction so consecutive choices see the latest
// committed snapshot. The Rust callback is synchronous and may reject corrupt data.
export function updateLatestCharacterState(update) {
    return transact('character_states', 'readwrite', tx => {
        const store = tx.objectStore('character_states');
        const request = store.get('latest');
        request.onsuccess = () => {
            const next = update(request.result);
            if (typeof next !== 'string') {
                tx.abort();
                return;
            }
            store.put(next, 'latest');
        };
    });
}

export function setLatestCharacterStateToIndexedDB(stateJson) {
    return write('character_states', 'latest', stateJson);
}

export async function getLatestCharacterStateFromIndexedDB() {
    return (await read('character_states', 'latest')) ?? null;
}

export function setRandomChoiceToIndexedDB(paragraphId, choiceIndex, originalChoices, selectedChoice) {
    return write('random_choices', `${paragraphId}:${choiceIndex}`, { originalChoices, selectedChoice })
        .catch(error => console.error('[IndexedDB] Could not save random choice', error));
}

export function getRandomChoiceFromIndexedDB(paragraphId, choiceIndex, callback) {
    return read('random_choices', `${paragraphId}:${choiceIndex}`).then(callback, error => {
        console.error('[IndexedDB] Could not read random choice', error);
        callback(null);
    });
}

export function clearChoicesAndRandomChoices() {
    return clearStores(['choices', 'random_choices']);
}

export function clearAllDisabledChoices() {
    return clearStores(['disabled_choices']);
}

// Preserve the existing settings menu's scope, including the character snapshot.
export function clearStoryChoices() {
    return clearStores(['choices', 'random_choices', 'disabled_choices']);
}

window.clearAllDisabledChoices = clearAllDisabledChoices;
