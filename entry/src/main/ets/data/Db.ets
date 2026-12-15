import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

/**
 * Realm equivalent: the app's local cache (users, mailboxes, folders, threads, messages, search history).
 * Objects are stored as JSON with the columns needed to query them.
 */
export class Db {
  static store: relationalStore.RdbStore | undefined = undefined;

  static async init(ctx: common.Context): Promise<void> {
    Db.store = await relationalStore.getRdbStore(ctx, {
      name: 'mailboxes.db',
      securityLevel: relationalStore.SecurityLevel.S2
    } as relationalStore.StoreConfig);
    const sqls = [
      'CREATE TABLE IF NOT EXISTS user_profile (id INTEGER PRIMARY KEY, json TEXT)',
      'CREATE TABLE IF NOT EXISTS mailbox (object_id TEXT PRIMARY KEY, user_id INTEGER, mailbox_id INTEGER, json TEXT)',
      'CREATE TABLE IF NOT EXISTS folder (mb TEXT, id TEXT, json TEXT, PRIMARY KEY (mb, id))',
      'CREATE TABLE IF NOT EXISTS thread (mb TEXT, folder_id TEXT, uid TEXT, date TEXT, json TEXT, PRIMARY KEY (mb, folder_id, uid))',
      'CREATE TABLE IF NOT EXISTS message (mb TEXT, uid TEXT, json TEXT, PRIMARY KEY (mb, uid))',
      'CREATE TABLE IF NOT EXISTS kv (mb TEXT, k TEXT, v TEXT, PRIMARY KEY (mb, k))'
    ];
    for (const s of sqls) {
      await Db.store.executeSql(s);
    }
  }

  static rows(sql: string, args: relationalStore.ValueType[] = []): string[] {
    const out: string[] = [];
    if (!Db.store) {
      return out;
    }
    try {
      const rs = Db.store.querySqlSync(sql, args);
      while (rs.goToNextRow()) {
        out.push(rs.getString(0));
      }
      rs.close();
    } catch (e) {
      hilog.error(0x0000, 'Db', 'query failed %{public}s %{public}s', sql, JSON.stringify(e));
    }
    return out;
  }

  static exec(sql: string, args: relationalStore.ValueType[] = []): void {
    if (!Db.store) {
      return;
    }
    try {
      Db.store.executeSync(sql, args);
    } catch (e) {
      hilog.error(0x0000, 'Db', 'exec failed %{public}s %{public}s', sql, JSON.stringify(e));
    }
  }

  static tx(f: () => void): void {
    if (!Db.store) {
      return;
    }
    Db.store.beginTransaction();
    try {
      f();
      Db.store.commit();
    } catch (e) {
      Db.store.rollBack();
      hilog.error(0x0000, 'Db', 'tx failed %{public}s', JSON.stringify(e));
    }
  }

  static kvGet(mb: string, k: string): string | undefined {
    const r = Db.rows('SELECT v FROM kv WHERE mb = ? AND k = ?', [mb, k]);
    return r.length > 0 ? r[0] : undefined;
  }

  static kvSet(mb: string, k: string, v: string): void {
    Db.exec('INSERT OR REPLACE INTO kv (mb, k, v) VALUES (?, ?, ?)', [mb, k, v]);
  }

  static clearMailbox(mb: string): void {
    Db.tx(() => {
      Db.exec('DELETE FROM folder WHERE mb = ?', [mb]);
      Db.exec('DELETE FROM thread WHERE mb = ?', [mb]);
      Db.exec('DELETE FROM message WHERE mb = ?', [mb]);
      Db.exec('DELETE FROM kv WHERE mb = ?', [mb]);
    });
  }
}
