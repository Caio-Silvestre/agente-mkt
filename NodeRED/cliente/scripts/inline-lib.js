#!/usr/bin/env node
/**
 * Regenera kpi-lead-clientes.js e lista-lead-clientes.js com lib embutida.
 * Uso: node scripts/inline-lib.js
 */
const fs = require("fs");
const path = require("path");

const root = path.join(__dirname, "..");
const lib = fs
  .readFileSync(path.join(root, "lib/buildClienteMatchSql.js"), "utf8")
  .replace(/^\/\*\*[\s\S]*?\*\/\n\n/, "")
  .replace(/\nfunction loadMatchSql[\s\S]*$/, "");

function inline(tailFile, title) {
  const tail = fs
    .readFileSync(path.join(root, tailFile), "utf8")
    .replace(/^[\s\S]*?\/\/ ─── Lógica do endpoint[\s\S]*?\n\n/, "");

  const header = `/**
 * Node-RED — Function node: ${title}
 * SCRIPT AUTOCONTIDO — cole este arquivo inteiro no function node.
 * Não usa require/module. Gerado por scripts/inline-lib.js
 */

// ─── SQL builders (match, dedup, período) ───────────────────────────────────
${lib}
// ─── Lógica do endpoint ──────────────────────────────────────────────────────

`;

  const body = tail.replace(/matchSql\./g, "");
  return header + body;
}

// Preserva só a seção "Lógica do endpoint" dos arquivos atuais
function extractTail(file) {
  const content = fs.readFileSync(path.join(root, file), "utf8");
  const marker = "// ─── Lógica do endpoint";
  const idx = content.indexOf(marker);
  if (idx === -1) {
    throw new Error(`${file}: marcador não encontrado`);
  }
  return content.slice(idx + marker.length).replace(/^[\s\S]*?\n\n/, "");
}

function write(file, title) {
  const tail = extractTail(file);
  const header = `/**
 * Node-RED — Function node: ${title}
 * SCRIPT AUTOCONTIDO — cole este arquivo inteiro no function node.
 * Não usa require/module. Gerado por scripts/inline-lib.js
 */

// ─── SQL builders (match, dedup, período) ───────────────────────────────────
${lib}
// ─── Lógica do endpoint ──────────────────────────────────────────────────────

`;
  fs.writeFileSync(path.join(root, file), header + tail.replace(/matchSql\./g, ""));
}

write("kpi-lead-clientes.js", "KPI Lead Cliente");
write("lista-lead-clientes.js", "Lista Lead Clientes (newClientes)");
console.log("OK: kpi-lead-clientes.js e lista-lead-clientes.js regenerados");
