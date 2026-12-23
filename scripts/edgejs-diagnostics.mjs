import { createReadStream, createWriteStream } from "node:fs"
import { createRequire } from "node:module"
import { resolve } from "node:path"
import { createInterface } from "node:readline"
import { pathToFileURL } from "node:url"

// Resolve from the project, including dependencies hoisted by a workspace.
async function loadCompiler() {
  const project = createRequire(resolve("package.json"))
  const { Edge, EdgeError } = await import(pathToFileURL(project.resolve("edge.js")))
  const { compiler } = Edge.create()
  if (typeof compiler.compileRaw !== "function" || typeof EdgeError !== "function") {
    throw new Error("Unsupported edge.js compiler")
  }
  return { compiler, EdgeError }
}

const { compiler, EdgeError } = await loadCompiler().catch(() => process.exit(2))
// Read and write the job descriptors directly, including Neovim socket pairs.
const input = createInterface({ input: createReadStream(null, { fd: 0 }), crlfDelay: Infinity })
const output = createWriteStream(null, { fd: 1 })
for await (const line of input) {
  const { id, buf, path, text } = JSON.parse(line)
  const result = { id, buf }
  try {
    // Compile without rendering the template or booting the application.
    compiler.compileRaw(text, path)
  } catch (error) {
    // Generated JavaScript errors may have no location in the original file.
    if (error instanceof EdgeError && Number.isInteger(error.line) && Number.isInteger(error.col)) {
      const { line, col, message, code } = error
      result.diagnostic = { line, col, message, code }
    }
  }
  output.write(JSON.stringify(result) + "\n")
}
