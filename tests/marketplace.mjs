// Used by the compatibility job with the pinned upstream checker beside the repo.
import {readFileSync, readdirSync} from "node:fs"
import {checkQmlCompatibility, isExcludedCompatQmlPath, validatePluginManifest} from "../../compat-check.mjs"

const paths = readdirSync(".", {recursive:true})
const manifest = JSON.parse(readFileSync("manifest.json", "utf8"))
const sources = paths.filter(path => path.endsWith(".qml") && !isExcludedCompatQmlPath(path))
  .map(path => ({path, content: readFileSync(path, "utf8")}))
const validation = validatePluginManifest(manifest, new Set(paths))
const checks = Array.isArray(validation) ? validation : validation.checks
const issues = [...checks, ...checkQmlCompatibility(sources, manifest)]
for (const issue of issues) console.log(issue.severity, issue.id, issue.message)
if (issues.some(issue => issue.severity === "error")) process.exitCode = 1
