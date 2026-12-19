import assert from "node:assert/strict"
import test from "node:test"
import {readFileSync, existsSync, readdirSync, lstatSync} from "node:fs"

const manifest = JSON.parse(readFileSync("manifest.json"))
test("marketplace package shape", () => {
  assert.equal(manifest.schemaVersion, 1)
  assert.equal(manifest.id, "io.github.nsumbadze.rubato")
  assert.deepEqual(manifest.kinds.sort(), ["bar-widget", "service"])
  for (const key of ["name","description","author","version","license"]) assert.ok(manifest[key].trim())
  for (const key of ["barWidget","service"]) {
    const file = manifest.entryPoints[key]
    assert.match(file, /^[A-Za-z]+\.qml$/)
    assert.ok(existsSync(file))
  }
  for (const file of ["preview.png","README.md","LICENSE"]) assert.ok(existsSync(file))
})
function runtime(dir) {
  const files = []
  for (const name of readdirSync(dir)) {
    if (name.startsWith(".") || name === "tests") continue
    const path = dir + "/" + name
    const info = lstatSync(path)
    assert.ok(!info.isSymbolicLink(), path)
    if (info.isDirectory()) files.push(...runtime(path))
    else if (/\.(js|qml)$/.test(path)) files.push(path)
  }
  return files
}
test("no external launch, direct artwork image binding or automatic text sinks", () => {
  const catalog = JSON.parse(readFileSync("i18n/en.json"))
  for (const file of runtime(".")) {
    const source = readFileSync(file,"utf8")
    assert.doesNotMatch(source, /execDetached|\.run\(|XMLHttpRequest|Qt\.openUrlExternally|Text\.AutoText|source:\s*.*trackArtUrl/)
    if (/\bText\s*\{/.test(source)) assert.match(source,/textFormat: Text\.PlainText/)
    for (const [,key] of source.matchAll(/\.t\("([a-zA-Z]+)"\)/g)) assert.ok(catalog[key], key)
  }
})
