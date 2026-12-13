/** A repeated announcement supersedes any unresolved callback for the same service. */
export class ResolutionTracker {
  private serial: number = 0;
  private requests: Map<string, number> = new Map();
  private failures: Set<string> = new Set();

  get pending(): number {
    return this.requests.size;
  }

  get failed(): number {
    return this.failures.size;
  }

  begin(key: string): number {
    this.failures.delete(key);
    this.requests.set(key, ++this.serial);
    return this.serial;
  }

  finish(key: string, token: number, resolved: boolean): boolean {
    if (this.requests.get(key) !== token) {
      return false;
    }
    this.requests.delete(key);
    if (!resolved) {
      this.failures.add(key);
    }
    return true;
  }

  lost(key: string): void {
    this.requests.delete(key);
    this.failures.delete(key);
  }
}
