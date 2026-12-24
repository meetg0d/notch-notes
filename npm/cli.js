#!/usr/bin/env node
// Puts Notch Notes in the Applications folder and opens it.
import { execFileSync } from "node:child_process";
import { accessSync, constants, existsSync, mkdirSync, mkdtempSync, readFileSync, renameSync, rmSync } from "node:fs";
import { homedir, release } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const appName = "Notch Notes.app";
const bundleId = "com.ozzy.notchnotes";
const packagedApp = fileURLToPath(new URL(appName, import.meta.url));
// The package has a longer name on GitHub Packages.
const { name } = JSON.parse(readFileSync(new URL("package.json", import.meta.url), "utf8"));

const usage = `Usage: npx ${name}

Puts Notch Notes in your Applications folder and opens it.
To update, run npx ${name}@latest`;

function stop(message) {
  console.error(message);
  process.exit(1);
}

/** Tools are called by their full path, so nothing else with the same name can step in. */
function run(tool, ...args) {
  return execFileSync(tool, args, { encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] }).trim();
}

/** Asks the Mac and not Node, which may itself be the Intel version. */
function isAppleSilicon() {
  try {
    return run("/usr/sbin/sysctl", "-n", "hw.optional.arm64") === "1";
  } catch {
    return false;
  }
}

function applicationsFolder() {
  try {
    accessSync("/Applications", constants.W_OK);
    return "/Applications";
  } catch {
    // Accounts that may not change the shared folder can have one of their own.
    const own = join(homedir(), "Applications");
    mkdirSync(own, { recursive: true });
    return own;
  }
}

function isNotchNotes(app) {
  try {
    return run("/usr/bin/plutil", "-extract", "CFBundleIdentifier", "raw", join(app, "Contents/Info.plist")) === bundleId;
  } catch {
    return false;
  }
}

function install() {
  const folder = applicationsFolder();
  const app = join(folder, appName);
  const isUpdate = existsSync(app);
  if (isUpdate && !isNotchNotes(app)) stop(`${app} is a different app. Move it somewhere else and try again.`);

  // The new version is complete before the old one is touched, so a failed copy changes nothing.
  const staging = mkdtempSync(join(folder, ".notch-notes-"));
  const fresh = join(staging, "new.app");
  const old = join(staging, "old.app");
  try {
    run("/usr/bin/ditto", packagedApp, fresh);
    if (isUpdate) renameSync(app, old);
    try {
      renameSync(fresh, app);
    } catch (error) {
      if (isUpdate) renameSync(old, app);
      throw error;
    }
  } finally {
    rmSync(staging, { recursive: true, force: true });
  }
  return app;
}

const [argument] = process.argv.slice(2);
if (argument === "--help" || argument === "-h") {
  console.log(usage);
  process.exit();
}
if (argument) stop(usage);

if (process.platform !== "darwin") stop("Notch Notes is a Mac app.");
// Darwin 23 is macOS 14.
if (parseInt(release(), 10) < 23) stop("Notch Notes needs macOS 14 or later.");
if (!isAppleSilicon()) stop("Notch Notes needs a Mac with Apple silicon.");

try {
  const app = install();
  // A new copy makes a running one save its notes and quit.
  run("/usr/bin/open", "-n", app);
  console.log(`Notch Notes is open, and installed at ${app}\nHover over the notch to see your notes.`);
} catch (error) {
  stop(`Could not install Notch Notes. ${(error.stderr || error.message).trim()}`);
}
