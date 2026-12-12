export interface ScanRequest {
  start: (dispatch: (write: () => void) => void) => boolean;
  stop: () => void;
  schedule: (expire: () => void) => () => void;
}

export interface ScanListener {
  onUpdate: () => void;
  onComplete: () => void;
}

export interface ScanHandle {
  stop: (notifyComplete?: boolean) => void;
}

export class ScanSession {
  private current?: ScanHandle;
  private stopping: boolean = false;

  isScanning(): boolean {
    return this.current !== undefined;
  }

  stop(notifyComplete: boolean = true): void {
    this.current?.stop(notifyComplete);
  }

  start(request: ScanRequest, listener: ScanListener): ScanHandle | undefined {
    if (this.current || this.stopping) {
      return undefined;
    }
    let cancel: () => void = () => {};
    let ready = false;
    const pending: Array<() => void> = [];
    const handle: ScanHandle = {
      stop: (notifyComplete: boolean = true) => {
        if (this.current !== handle) {
          return;
        }
        this.current = undefined;
        this.stopping = true;
        try {
          cancel();
          request.stop();
        } finally {
          this.stopping = false;
        }
        if (notifyComplete && ready) {
          listener.onComplete();
        }
      }
    };
    this.current = handle;
    try {
      // Mock BLE can publish synchronously before the transport reports success.
      const started = request.start((write: () => void) => {
        if (this.current !== handle) {
          return;
        }
        if (!ready) {
          pending.push(write);
          return;
        }
        write();
        listener.onUpdate();
      });
      if (!started || this.current !== handle) {
        handle.stop(false);
        return undefined;
      }
      cancel = request.schedule(() => handle.stop());
      for (const write of pending) {
        write();
      }
      pending.length = 0;
      ready = true;
      listener.onUpdate();
      return handle;
    } catch (err) {
      handle.stop(false);
      throw err instanceof Error ? err : new Error(String(err));
    }
  }
}
