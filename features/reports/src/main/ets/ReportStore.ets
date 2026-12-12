import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { ReportDraft } from 'foundation';
import { Report } from './Report';

let connection: Promise<relationalStore.RdbStore> | undefined;

export function validateReportVersion(version: number): void {
  if (version !== 0 && version !== 1) {
    throw new Error('Unsupported report schema');
  }
}

async function openStore(context: common.UIAbilityContext): Promise<relationalStore.RdbStore> {
  const db = await relationalStore.getRdbStore(context, {
    name: 'reports.db', securityLevel: relationalStore.SecurityLevel.S3
  });
  validateReportVersion(db.version);
  if (db.version === 0) {
    db.beginTransaction();
    try {
      await db.executeSql('CREATE TABLE IF NOT EXISTS reports (id INTEGER PRIMARY KEY AUTOINCREMENT,' +
        'created INTEGER NOT NULL, kind TEXT NOT NULL, summary TEXT NOT NULL, note TEXT, source INTEGER)');
      await db.executeSql('CREATE INDEX IF NOT EXISTS by_time ON reports(created DESC, id DESC)');
      await db.executeSql('CREATE INDEX IF NOT EXISTS by_source ON reports(source)');
      db.version = 1;
      db.commit();
    } catch (error) {
      db.rollBack();
      throw error instanceof Error ? error : new Error(String(error));
    }
  }
  return db;
}

async function database(context: common.UIAbilityContext): Promise<relationalStore.RdbStore> {
  if (!connection) {
    connection = openStore(context);
  }
  try {
    return await connection;
  } catch (error) {
    connection = undefined;
    throw error instanceof Error ? error : new Error(String(error));
  }
}

function read(db: relationalStore.RdbStore, clause: string, params: number[]): Report[] {
  const result = db.querySqlSync('SELECT id, created, kind, summary, note, source FROM reports ' + clause, params);
  const rows: Report[] = [];
  try {
    while (result.goToNextRow()) {
      rows.push({
        id: result.getLong(0), createdAt: result.getLong(1), kind: result.getString(2),
        summary: result.getString(3), note: result.isColumnNull(4) ? undefined : result.getString(4),
        sourceId: result.isColumnNull(5) ? undefined : result.getLong(5)
      });
    }
    return rows;
  } finally {
    result.close();
  }
}

export async function saveReport(context: common.UIAbilityContext, draft: ReportDraft): Promise<number> {
  const db = await database(context);
  db.beginTransaction();
  try {
    const source = draft.sourceId ? read(db, 'WHERE id = ?', [draft.sourceId])[0] : undefined;
    const values: relationalStore.ValuesBucket = {
      created: draft.createdAt, kind: draft.kind, summary: draft.summary,
      note: draft.note ?? null, source: source && source.kind === draft.kind ? source.id : null
    };
    const id = db.insertSync('reports', values);
    if (id <= 0) {
      throw new Error('Insert failed');
    }
    db.commit();
    return id;
  } catch (error) {
    db.rollBack();
    throw error instanceof Error ? error : new Error(String(error));
  }
}

export async function deleteReport(context: common.UIAbilityContext, id: number): Promise<void> {
  const db = await database(context);
  db.beginTransaction();
  try {
    const values: relationalStore.ValuesBucket = { source: null };
    db.updateSync(values, new relationalStore.RdbPredicates('reports').equalTo('source', id));
    db.deleteSync(new relationalStore.RdbPredicates('reports').equalTo('id', id));
    db.commit();
  } catch (error) {
    db.rollBack();
    throw error instanceof Error ? error : new Error(String(error));
  }
}

export async function reportsPage(context: common.UIAbilityContext, offset: number): Promise<Report[]> {
  return read(await database(context), 'ORDER BY created DESC, id DESC LIMIT 20 OFFSET ?', [offset]);
}

export async function lookup(context: common.UIAbilityContext, id: number): Promise<Report | undefined> {
  return read(await database(context), 'WHERE id = ?', [id])[0];
}

export async function clearReports(context: common.UIAbilityContext): Promise<void> {
  const db = await database(context);
  await db.executeSql('DELETE FROM reports');
}
