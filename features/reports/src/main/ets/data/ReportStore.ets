import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import { parseCheckKind, ReportDraft } from 'foundation';
import { Report } from '../domain/Report';

import { encodeMetrics, decodeMetrics } from '../domain/Metrics';

const ADD_METRICS = 'ALTER TABLE reports ADD COLUMN metrics TEXT';
const DETACH_SOURCE = 'UPDATE reports SET source = NULL WHERE source = ?';
const DELETE_ONE = 'DELETE FROM reports WHERE id = ?';

let connection: Promise<relationalStore.RdbStore> | undefined;

export function validateReportVersion(version: number): void {
  if (version !== 0 && version !== 1 && version !== 2) {
    throw new Error('Unsupported report schema');
  }
}

async function openStore(context: common.UIAbilityContext): Promise<relationalStore.RdbStore> {
  const db = await relationalStore.getRdbStore(context, {
    name: 'reports.db', securityLevel: relationalStore.SecurityLevel.S3
  });
  validateReportVersion(db.version);
  if (db.version < 2) {
    db.beginTransaction();
    try {
      if (db.version === 0) {
        await db.executeSql('CREATE TABLE IF NOT EXISTS reports (id INTEGER PRIMARY KEY AUTOINCREMENT,' +
          'created INTEGER NOT NULL, kind TEXT NOT NULL, summary TEXT NOT NULL, note TEXT, source INTEGER)');
        await db.executeSql('CREATE INDEX IF NOT EXISTS by_time ON reports(created DESC, id DESC)');
        await db.executeSql('CREATE INDEX IF NOT EXISTS by_source ON reports(source)');
      }
      await db.executeSql(ADD_METRICS);
      db.version = 2;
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

async function read(db: relationalStore.RdbStore, clause: string, params: number[]): Promise<Report[]> {
  const result = await db.querySql('SELECT id, created, kind, summary, note, source, metrics FROM reports ' + clause, params);
  const rows: Report[] = [];
  try {
    while (result.goToNextRow()) {
      const kind = parseCheckKind(result.getString(2));
      if (kind === undefined) {
        continue;
      }
      rows.push({
        id: result.getLong(0), createdAt: result.getLong(1), kind,
        summary: result.getString(3), note: result.isColumnNull(4) ? undefined : result.getString(4),
        sourceId: result.isColumnNull(5) ? undefined : result.getLong(5),
        metrics: decodeMetrics(result.isColumnNull(6) ? null : result.getString(6))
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
    const source = draft.sourceId ? (await read(db, 'WHERE id = ?', [draft.sourceId]))[0] : undefined;
    const values: relationalStore.ValuesBucket = {
      created: draft.createdAt, kind: draft.kind, summary: draft.summary,
      metrics: draft.metrics === undefined ? null : encodeMetrics(draft.metrics),
      note: draft.note ?? null, source: source && source.kind === draft.kind ? source.id : null
    };
    const id = await db.insert('reports', values);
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
    await db.executeSql(DETACH_SOURCE, [id]);
    await db.executeSql(DELETE_ONE, [id]);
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
  return (await read(await database(context), 'WHERE id = ?', [id]))[0];
}

export async function clearReports(context: common.UIAbilityContext): Promise<void> {
  const db = await database(context);
  await db.executeSql('DELETE FROM reports');
}
