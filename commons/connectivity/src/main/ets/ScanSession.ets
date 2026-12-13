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

  owns(handle: ScanHandle | undefined): boolean {
    return handle !== undefined && this.current === handle;
  }

  start(request: ScanRequest, listener: ScanListener,
    attach?: (handle: ScanHandle) => void): ScanHandle | undefined {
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
      attach?.(handle);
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
        if (this.current === handle) {
          listener.onUpdate();
        }
      });
      if (!started || this.current !== handle) {
        handle.stop(false);
        return undefined;
      }
      cancel = request.schedule(() => handle.stop());
      if (this.current !== handle) {
        cancel();
        return undefined;
      }
      for (const write of pending) {
        if (this.current !== handle) {
          return undefined;
        }
        write();
      }
      pending.length = 0;
      if (this.current !== handle) {
        return undefined;
      }
      ready = true;
      listener.onUpdate();
      return handle;
    } catch (err) {
      handle.stop(false);
      throw err instanceof Error ? err : new Error(String(err));
    }
  }
}

export class ScanOwner {
  private session: ScanSession;
  private handle?: ScanHandle;

  constructor(session: ScanSession) {
    this.session = session;
  }

  isScanning(): boolean {
    return this.session.owns(this.handle);
  }

  start(request: ScanRequest, listener: ScanListener): boolean {
    return this.session.start(request, listener, (handle: ScanHandle) => {
      this.handle = handle;
    }) !== undefined;
  }

  stop(notifyComplete: boolean = true): void {
    this.handle?.stop(notifyComplete);
  }
}
