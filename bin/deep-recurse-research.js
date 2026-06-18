#!/usr/bin/env node
"use strict";

const fs = require("fs");
const os = require("os");
const path = require("path");

const SKILL_NAME = "deep-recurse-research";

function usage(exitCode = 0) {
  const output = exitCode === 0 ? console.log : console.error;
  output(`Usage:
  deep-recurse-research install [--agent codex|cursor|both] [--target <dir>] [--dry-run] [--no-backup]

Options:
  --agent       Install target agent when --target is not provided. Default: both
  --target      Custom skills root directory. Installs to <dir>/${SKILL_NAME}
  --dry-run     Show planned actions without writing files
  --no-backup   Refuse to overwrite an existing skill directory
  --help        Show this help
`);
  process.exit(exitCode);
}

function parseArgs(argv) {
  const args = {
    command: argv[0],
    agent: "both",
    target: null,
    dryRun: false,
    noBackup: false
  };

  for (let i = 1; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === "--help" || arg === "-h") usage(0);
    if (arg === "--dry-run") {
      args.dryRun = true;
    } else if (arg === "--no-backup") {
      args.noBackup = true;
    } else if (arg === "--agent") {
      args.agent = argv[++i];
    } else if (arg === "--target") {
      args.target = argv[++i];
    } else {
      console.error(`Unknown option: ${arg}`);
      usage(1);
    }
  }

  if (args.command !== "install") usage(args.command ? 1 : 0);
  if (!["codex", "cursor", "both"].includes(args.agent)) {
    console.error("--agent must be one of codex, cursor, both");
    usage(1);
  }
  if (args.target === "") {
    console.error("--target requires a directory");
    usage(1);
  }

  return args;
}

function homePath(...segments) {
  return path.join(os.homedir(), ...segments);
}

function resolveSkillSource() {
  const candidates = [
    path.resolve(__dirname, "..", "skill", SKILL_NAME),
    path.resolve(__dirname, "..", "dist", "public", "skill", SKILL_NAME),
    path.resolve(__dirname, "..", ".cursor", "skills", SKILL_NAME)
  ];

  for (const candidate of candidates) {
    if (fs.existsSync(path.join(candidate, "SKILL.md"))) {
      return candidate;
    }
  }

  throw new Error("Could not find packaged SKILL.md.");
}

function timestamp() {
  const date = new Date();
  const pad = (value) => String(value).padStart(2, "0");
  return [
    date.getFullYear(),
    pad(date.getMonth() + 1),
    pad(date.getDate()),
    pad(date.getHours()),
    pad(date.getMinutes()),
    pad(date.getSeconds())
  ].join("");
}

function defaultRoots(agent) {
  const roots = [];
  if (agent === "codex" || agent === "both") roots.push(homePath(".codex", "skills"));
  if (agent === "cursor" || agent === "both") roots.push(homePath(".cursor", "skills"));
  return roots;
}

function installOne(source, skillsRoot, options) {
  const destination = path.resolve(skillsRoot, SKILL_NAME);
  const backup = `${destination}.backup-${timestamp()}`;

  if (options.dryRun) {
    console.log(`[dry-run] install ${source} -> ${destination}`);
    if (fs.existsSync(destination)) {
      const note = options.noBackup ? "would refuse existing directory" : `would backup to ${backup}`;
      console.log(`[dry-run] ${note}`);
    }
    return;
  }

  fs.mkdirSync(skillsRoot, { recursive: true });

  if (fs.existsSync(destination)) {
    if (options.noBackup) {
      throw new Error(`Refusing to overwrite existing skill directory: ${destination}`);
    }
    fs.renameSync(destination, backup);
    console.log(`Backed up existing skill to ${backup}`);
  }

  fs.cpSync(source, destination, { recursive: true });
  console.log(`Installed ${SKILL_NAME} to ${destination}`);
}

function install(args) {
  const source = resolveSkillSource();
  const roots = args.target ? [path.resolve(args.target)] : defaultRoots(args.agent);

  for (const root of roots) {
    installOne(source, root, args);
  }

  if (!args.dryRun) {
    console.log("Done. Restart or refresh your AI agent if it does not discover new skills immediately.");
  }
}

try {
  install(parseArgs(process.argv.slice(2)));
} catch (error) {
  console.error(error.message);
  process.exit(1);
}
