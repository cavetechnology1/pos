'use strict';

/**
 * The few document operations the backend needs. Every collection is
 * server-only (firestore.rules deny all client access); the desktop app only
 * talks to the HTTP API.
 *
 *   get(path) / set(path, data) / atomic(fn(tx)) / list(collection, field, value, limit)
 *
 * Transactions: all reads before writes (Firestore's rule, enforced by the
 * memory store too).
 */
class FirestoreStore {
    constructor(db) {
        this.db = db;
    }
    async get(path) {
        const doc = await this.db.doc(path).get();
        return doc.exists ? doc.data() : null;
    }
    async set(path, data) {
        await this.db.doc(path).set(data);
    }
    async list(collection, field, value, limit) {
        const snap = await this.db.collection(collection).where(field, '==', value).limit(limit).get();
        return snap.docs.map((d) => d.data());
    }
    /** Every document of a collection, in pages (daily job). */
    async *all(collection, pageSize = 200) {
        let last = null;
        for (;;) {
            let q = this.db.collection(collection).orderBy('__name__').limit(pageSize);
            if (last) q = q.startAfter(last);
            const page = await q.get();
            for (const d of page.docs) yield d.data();
            if (page.size < pageSize) return;
            last = page.docs[page.docs.length - 1];
        }
    }
    atomic(work) {
        return this.db.runTransaction((tx) =>
            work({
                get: async (path) => {
                    const doc = await tx.get(this.db.doc(path));
                    return doc.exists ? doc.data() : null;
                },
                set: (path, data) => {
                    tx.set(this.db.doc(path), data);
                },
                delete: (path) => {
                    tx.delete(this.db.doc(path));
                },
            }),
        );
    }
}

/** For tests: transactions run one at a time on a copy that replaces the data only when they finish. */
class MemoryStore {
    constructor() {
        this.data = new Map();
        this.queue = Promise.resolve();
    }
    async get(path) {
        return this.data.has(path) ? structuredClone(this.data.get(path)) : null;
    }
    async set(path, data) {
        this.data.set(path, structuredClone(data));
    }
    async list(collection, field, value, limit) {
        const out = [];
        for (const [path, doc] of this.data) {
            const parts = path.split('/');
            if (parts.length === 2 && parts[0] === collection && doc[field] === value) out.push(structuredClone(doc));
        }
        return out.slice(0, limit);
    }
    async *all(collection) {
        const keys = [...this.data.keys()].filter((p) => p.split('/').length === 2 && p.startsWith(collection + '/')).sort();
        for (const k of keys) yield structuredClone(this.data.get(k));
    }
    async atomic(work) {
        const previous = this.queue;
        let release;
        this.queue = new Promise((resolve) => {
            release = resolve;
        });
        await previous;
        const next = new Map(this.data);
        try {
            let wrote = false;
            const result = await work({
                get: async (path) => {
                    if (wrote) throw new Error('Firestore transactions require all reads to be executed before all writes.');
                    return next.has(path) ? structuredClone(next.get(path)) : null;
                },
                set: (path, data) => {
                    wrote = true;
                    next.set(path, structuredClone(data));
                },
                delete: (path) => {
                    wrote = true;
                    next.delete(path);
                },
            });
            this.data = next;
            return result;
        } finally {
            release();
        }
    }
}

module.exports = { FirestoreStore, MemoryStore };
