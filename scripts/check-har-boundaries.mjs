import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { dirname, join, resolve, relative } from 'node:path';
import { pathToFileURL } from 'node:url';

const allowed = new Map([
  ['entry', ['foundation', 'connectivity', 'nearby', 'diagnostics', 'reports']],
  ['foundation', []],
  ['connectivity', ['foundation']],
  ['nearby', ['foundation', 'connectivity']],
  ['diagnostics', ['foundation', 'connectivity']],
  ['reports', ['foundation']]
]);
const dirs = new Map([...allowed.keys()].map(name => [name, name === 'entry' ? name :
  (['foundation', 'connectivity'].includes(name) ? 'commons/' : 'features/') + name]));

// Preserve quoted strings while removing comments. Never execute manifest content.
const literals = /"(?:\\[\s\S]|[^"\\])*"|'(?:\\[\s\S]|[^'\\])*'|`(?:\\[\s\S]|[^`\\])*`|\/\/[^\n]*|\/\*[\s\S]*?\*\//g;
function read(file) {
  return readFileSync(file, 'utf8').replace(literals, token => token.startsWith('/') ? ' ' : token);
}

// OHPM manifests use JSON plus comments, bare keys, single quotes and trailing commas.
function manifest(file) {
  const strings = [];
  const masked = read(file).replace(literals, s => {
    strings.push(s.startsWith("'") ? '"' + s.slice(1, -1).replace(/\\'/g, "'").replace(/"/g, '\\"') + '"' : s);
    return '#' + (strings.length - 1);
  });
  return JSON.parse(masked.replace(/([{,]\s*)([\w$]+)\s*:/g, '$1"$2":')
    .replace(/,\s*([}\]])/g, '$1').replace(/#(\d+)/g, (_, i) => strings[i]));
}

function* sources(dir) {
  for (const item of readdirSync(dir, { withFileTypes: true })) {
    const path = join(dir, item.name);
    if (item.isDirectory() && !['build', 'oh_modules', 'node_modules', '.hvigor'].includes(item.name)) {
      yield* sources(path);
    } else if (item.isFile() && /\.e?ts$/.test(item.name)) {
      yield path;
    }
  }
}

const implementationPath = /(^|\/)(data|presentation|platform)\//;
const layeredFeatures = new Set(['diagnostics', 'reports']);

function layerOf(local) {
  const match = local.match(/(^|\/)(domain|data|presentation|platform)\//);
  return match?.[2] ?? null;
}

function implementationExports(index, pattern = implementationPath) {
  const names = new Set();
  if (!existsSync(index)) return names;
  const exports = /\bexport\s+(?:type\s+)?(\*|\{[^}]*\})\s*from\s*['"]([^'"]+)['"]/g;
  for (const [, clause, spec] of read(index).matchAll(exports)) {
    if (!pattern.test(spec)) continue;
    if (clause === '*') names.add('*');
    else for (const item of clause.slice(1, -1).split(',')) {
      if (item.trim()) names.add(item.trim().split(/\s+/).at(-1));
    }
  }
  return names;
}

function importsImplementation(prefix, names) {
  if (!names.size) return false;
  const named = prefix.match(/\{([^{}]*)\}\s*$/);
  if (!named || names.has('*')) return true;
  return named[1].split(',').some(item => names.has(item.trim().replace(/^type\s+/, '').split(/\s+/)[0]));
}

export function checkGraph(root) {
  const implementations = new Map([...dirs].map(([name, dir]) =>
    [name, implementationExports(resolve(root, dir, 'Index.ets'))]));
  const dataImplementations = new Map([...dirs].map(([name, dir]) =>
    [name, implementationExports(resolve(root, dir, 'Index.ets'), /(^|\/)data\//)]));
  const errors = [];
  const edges = new Map();
  for (const [name, dir] of dirs) {
    const base = resolve(root, dir);
    if (!existsSync(base)) continue;
    const pkg = join(base, 'oh-package.json5');
    const report = (path, rule, target) => errors.push({ file: relative(root, path), rule, target });
    const dependencies = new Set();
    const devDependencies = new Set();
    function edge(path, target) {
      if (!allowed.get(name).includes(target)) report(path, 'forbidden-dependency', target);
      if (!edges.has(name)) edges.set(name, new Map());
      edges.get(name).set(target, path);
    }
    if (!existsSync(pkg)) report(pkg, 'missing-manifest', name);
    else {
      const config = manifest(pkg);
      for (const group of [config.dependencies, config.devDependencies, config.dynamicDependencies]) {
        for (const [key, value] of Object.entries(group ?? {})) {
          const dest = value.startsWith('file:') ? relative(root, resolve(base, value.slice(5))) : null;
          const target = [...dirs.keys()].find(n => dirs.get(n) === dest) ?? key;
          if (!dirs.has(target) && dest === null) continue;
          if (key !== target || dest !== dirs.get(target) || !existsSync(resolve(root, dest, 'oh-package.json5'))) {
            report(pkg, 'invalid-local-dependency', key);
          }
          (group === config.devDependencies ? devDependencies : dependencies).add(key);
          edge(pkg, target);
        }
      }
    }
    for (const path of sources(base)) {
      const modulePath = relative(base, path).replaceAll('\\', '/');
      const layer = layerOf(modulePath);
      const domain = layer === 'domain';
      const presentation = layer === 'presentation';
      const test = /^src\/(test|ohosTest)\//.test(relative(base, path));
      if (layeredFeatures.has(name) && modulePath.startsWith('src/main/ets/') && layer === null) {
        report(path, 'unlayered-feature-file');
      }
      const code = read(path);
      const imports = /\b(?:from\s*|import\s*\(?\s*)(['"`])([^'"`\n]+)\1/g;
      const tokens = new RegExp(imports.source + '|' + literals.source, 'g');
      for (const match of code.matchAll(tokens)) {
        const spec = match[2];
        if (!spec) continue;
        if (domain && /^@(kit|ohos|system)\./.test(spec)) report(path, 'domain-platform', spec);
        if (spec.startsWith('.')) {
          const local = relative(base, resolve(dirname(path), spec));
          const importedLayer = layerOf(local.replaceAll('\\', '/'));
          if (local.startsWith('../')) report(path, 'deep-import', spec);
          if (domain && implementationPath.test(local)) report(path, 'domain-layer', spec);
          if (presentation && importedLayer === 'data') {
            report(path, 'presentation-layer', spec);
          }
          continue;
        }
        const [target] = spec.split('/');
        if (!dirs.has(target)) continue;
        if (target !== spec) report(path, 'deep-import', spec);
        if (!dependencies.has(target) && !(test && devDependencies.has(target))) {
          report(path, 'undeclared-dependency', target);
        }
        if (domain && importsImplementation(code.slice(0, match.index), implementations.get(target))) {
          report(path, 'domain-layer', target);
        }
        if (presentation && importsImplementation(code.slice(0, match.index), dataImplementations.get(target))) {
          report(path, 'presentation-layer', target);
        }
        edge(path, target);
      }
    }
  }
  const visited = new Set();
  function visit(name, stack) {
    if (visited.has(name)) return;
    visited.add(name);
    for (const [target, path] of edges.get(name) ?? []) {
      if (stack.includes(target)) errors.push({ file: relative(root, path), rule: 'cycle', target });
      else visit(target, [...stack, target]);
    }
  }
  for (const name of edges.keys()) visit(name, [name]);
  return errors;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const errors = checkGraph(process.cwd());
  for (const { file, rule, target } of errors) console.error(file, rule, target);
  if (errors.length) process.exitCode = 1;
}
