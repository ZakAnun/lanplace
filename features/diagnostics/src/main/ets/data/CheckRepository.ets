import { CheckKind, CheckState } from 'foundation';

import { CheckObserver, CheckSource, DiagnosticRepository } from '../domain/DiagnosticRepository';

export class CheckRepository implements DiagnosticRepository {
  private source: CheckSource;

  constructor(source: CheckSource) {
    this.source = source;
  }

  prepare(kind: CheckKind): Promise<CheckState> {
    return this.source.prepare(kind);
  }

  discover(kind: CheckKind, observer: CheckObserver): boolean {
    return this.source.start(kind, observer.devices, observer.ipp, observer.sample, observer.failed,
      observer.progress, observer.printers);
  }

  stop(): void {
    this.source.stop();
  }
}

export function createDiagnosticRepository(source: CheckSource): DiagnosticRepository {
  return new CheckRepository(source);
}
