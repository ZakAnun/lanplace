export function lintErrors(report) {
  const errors = [];
  for (const file of report) {
    for (const message of file.messages ?? []) {
      if (message.severity === 'error') {
        errors.push({ filePath: file.filePath, line: message.line, message: message.message });
      }
    }
  }
  return errors;
}

export function lintWarnings(report) {
  let count = 0;
  for (const file of report) {
    for (const message of file.messages ?? []) {
      if (message.severity === 'warn') count++;
    }
  }
  return count;
}
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';


if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const report = JSON.parse(readFileSync(process.argv[2], 'utf8'));
  const errors = lintErrors(report);
  const warnings = lintWarnings(report);
  if (warnings > 0) console.log(`CodeLinter warnings: ${warnings}`);
  if (errors.length > 0) {
    console.error(JSON.stringify(errors, null, 2));
    process.exitCode = 1;
  }
}
