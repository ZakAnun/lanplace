import { readFileSync } from 'node:fs';

export function checkDeviceTestOutput(output) {
  const codes = [...output.matchAll(/^TestFinished-ResultCode:\s*(-?\d+)\s*$/gm)];
  if (codes.length === 0) {
    throw new Error('HDC output is missing TestFinished-ResultCode');
  }
  const code = Number(codes.at(-1)[1]);
  const messages = [...output.matchAll(/^TestFinished-ResultMsg:\s*(.*)$/gm)];
  const message = messages.at(-1)?.[1]?.trim() ?? '';
  if (code !== 0) {
    throw new Error(`Device tests failed (${code}): ${message || 'unknown error'}`);
  }
  return { code, message };
}

if (process.argv[1] && process.argv[1].endsWith('/device-test-result.mjs')) {
  try {
    const output = readFileSync(process.argv[2] ?? 0, 'utf8');
    checkDeviceTestOutput(output);
  } catch (error) {
    console.error(error instanceof Error ? error.message : String(error));
    process.exitCode = 1;
  }
}
