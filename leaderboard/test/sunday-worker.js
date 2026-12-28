import { handle } from "../src/index.js"

export default {
  fetch(request, env) {
    return handle(request, env, Date.UTC(2026, 11, 27, 12))
  }
}
