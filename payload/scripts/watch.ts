// Starts a turn in an idle session when the watcher asks for one; watch_ask in lib/patrol.sh says when, and in what words.
// The ask is `.bionic/tmp/watch-<session>.turn` under the session's root or a folder above it: its time, then the words.
// Claude Code runs this in an environment of its own, with neither Node nor a shell, so all it reaches comes through `$`.
import type { Register } from 'claude-code'

const LOOK_MS = 5_000
// The file stands until the turn takes it, so the ask already submitted is kept here: one ask starts one turn.
let asked = ''

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    const started = await next(e)
    $.clock.every(LOOK_MS, async () => {
      const name = `.bionic/tmp/watch-${await $.session.id()}.turn`
      for (let dir = await $.session.root(); dir !== ''; dir = dir.slice(0, dir.lastIndexOf('/'))) {
        if (!(await $.fs.exists(`${dir}/${name}`))) continue
        const ask = await $.fs.read(`${dir}/${name}`).catch(() => '')
        const text = ask.split('\n')[1]
        if (!text || ask === asked) return
        asked = ask
        await $.prompt.submit({ text })
        return
      }
    })
    return started
  })
}
