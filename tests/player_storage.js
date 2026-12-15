// Run only in the isolated origin created by phase2_reader.py.
function expect(actual, expected) {
    if (JSON.stringify(actual) !== JSON.stringify(expected)) {
        throw new Error(`Expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`);
    }
}

const stores = ['settings', 'choices', 'disabled_choices', 'random_choices',
    'choice_impacts', 'character_states'];

function connect(name, version, seedStores = []) {
    return new Promise((resolve, reject) => {
        const request = indexedDB.open(name, version);
        request.onerror = () => reject(request.error);
        request.onupgradeneeded = () => {
            const db = request.result;
            for (const store of seedStores) db.createObjectStore(store);
            const tx = request.transaction;
            tx.objectStore('choices').put(['existing'], 'one');
            tx.objectStore('settings').put('true', 'paper_mode_tutorial_seen');
            if (seedStores.includes('character_states')) {
                tx.objectStore('character_states').put('legacy', 'latest');
            }
        };
        request.onsuccess = () => resolve(request.result);
    });
}

async function rejects(operation) {
    try {
        await operation();
    } catch (error) {
        return;
    }
    throw new Error('Expected operation to fail');
}

const settings = m => new Promise(resolve => m.getSettingsFromIndexedDB(resolve));
const random = m => new Promise(resolve => m.getRandomChoiceFromIndexedDB('node', 2, resolve));

async function save(m, label, n) {
    await m.setSettingToIndexedDB('theme_mode', label);
    await m.setChoiceToIndexedDB('one', label);
    await m.setChoiceToIndexedDB('one', label);
    await m.setChoicesToIndexedDB('two', [label, 'end']);
    await m.setDisabledChoiceToIndexedDB('node', n);
    await m.setRandomChoiceToIndexedDB('node', 2, ['prod', 'test'], label);
    await m.setChoiceImpactsToIndexedDB('node', 2, label);
    await m.setLatestCharacterStateToIndexedDB(label);
}

async function check(m, label, n, cleared = false) {
    expect((await settings(m)).theme_mode, label);
    expect(await m.getChoiceFromIndexedDB('one'), cleared ? [] : ['existing', label]);
    expect(await m.getChoiceFromIndexedDB('two'), cleared ? [] : [label, 'end']);
    expect(await m.getDisabledChoicesFromIndexedDB('node'), cleared ? [] : [n]);
    expect((await random(m))?.selectedChoice, cleared ? undefined : label);
    expect(await m.getChoiceImpactsFromIndexedDB('node', 2), label);
    expect(await m.getLatestCharacterStateFromIndexedDB(), label);
}

export async function testStorage(version, complete) {
    const prod = await import('/player.js?production');
    const staging = await import('/player.js?staging');
    await rejects(() => prod.getChoiceFromIndexedDB('one'));
    prod.configurePlayerStorage('ifecaro');
    staging.configurePlayerStorage('ifecaro-staging');
    await rejects(() => prod.configurePlayerStorage('ifecaro-staging'));
    if (version) {
        const db = await connect('ifecaro', version, complete ? stores : stores.slice(0, 4));
        db.close();
    }

    // Random first must create the full schema even on old four-store databases.
    expect(await random(prod), undefined);
    const db = await connect('ifecaro');
    expect(db.version, 7);
    expect([...db.objectStoreNames], [...stores].sort());
    db.close();
    expect(await prod.getChoiceFromIndexedDB('one'), version ? ['existing'] : []);
    expect(await prod.getLatestCharacterStateFromIndexedDB(), complete ? 'legacy' : null);
    expect((await settings(prod)).paper_mode_tutorial_seen, version ? 'true' : undefined);
    if (!version) await prod.setChoicesToIndexedDB('one', ['existing']);
    await save(prod, 'prod', 1);
    expect(await settings(staging), {});
    expect(await staging.getChoiceFromIndexedDB('one'), []);
    expect(await staging.getDisabledChoicesFromIndexedDB('node'), []);
    expect(await random(staging), undefined);
    expect(await staging.getChoiceImpactsFromIndexedDB('node', 2), null);
    expect(await staging.getLatestCharacterStateFromIndexedDB(), null);
    await staging.setChoicesToIndexedDB('one', ['existing']);
    await save(staging, 'test', 2);
    await check(prod, 'prod', 1);
    await check(staging, 'test', 2);

    // Abort after the first clear request. No partial clear or early success.
    const clear = IDBObjectStore.prototype.clear;
    IDBObjectStore.prototype.clear = function () {
        if (this.name === 'random_choices') throw new Error('synthetic failure');
        return clear.call(this);
    };
    try {
        await rejects(() => staging.clearStoryChoices());
    } finally {
        IDBObjectStore.prototype.clear = clear;
    }
    await check(staging, 'test', 2);
    await staging.clearStoryChoices();
    await check(staging, 'test', 2, true);
    await check(prod, 'prod', 1);
    await save(staging, 'test', 2);
    await prod.clearStoryChoices();
    await check(prod, 'prod', 1, true);
    expect(await staging.getChoiceFromIndexedDB('one'), ['test']);
    expect(await staging.getDisabledChoicesFromIndexedDB('node'), [2]);
    expect((await random(staging)).selectedChoice, 'test');
}

export async function testUpgradeFailure() {
    const m = await import('/player.js');
    m.configurePlayerStorage('ifecaro');
    const held = await connect('ifecaro', 6, stores.slice(0, 4));
    await rejects(() => m.clearStoryChoices());
    held.close();
    const before = await connect('ifecaro');
    expect(before.version, 6);
    before.close();
    expect(await m.getChoiceFromIndexedDB('one'), ['existing']);

    // Snapshot updates run serially even when two choices are saved together.
    await m.setLatestCharacterStateToIndexedDB('0');
    const increment = previous => String(Number(previous) + 1);
    await Promise.all([m.updateLatestCharacterState(increment), m.updateLatestCharacterState(increment)]);
    expect(await m.getLatestCharacterStateFromIndexedDB(), '2');
    await rejects(() => m.updateLatestCharacterState(() => undefined));
    expect(await m.getLatestCharacterStateFromIndexedDB(), '2');

    const newer = await connect('ifecaro-staging', 8, stores);
    newer.close();
    const staging = await import('/player.js?newer');
    staging.configurePlayerStorage('ifecaro-staging');
    await rejects(() => staging.clearStoryChoices());
    expect(Boolean((await settings(staging)).__indexeddb_error), true);
    expect(await random(staging), null);
    expect(await m.getChoiceFromIndexedDB('one'), ['existing']);
}
