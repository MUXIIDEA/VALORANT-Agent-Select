/**
 * 冒烟测试：用 Electron 真实加载构建产物，模拟按 SPACE 跑完五种模式，
 * 校验「画面结果 / 轮次池 / 历史记录」一致，并导出截图。
 *
 * 运行：npm run build && env -u ELECTRON_RUN_AS_NODE ./node_modules/electron/dist/electron.exe scripts/smoke.cjs
 * 说明：窗口以 show:false 运行，CSS 动画不推进、合成器不主动出帧；
 *       因此注入「关闭入场动画」样式，并在截图前微调窗口尺寸强制重绘。
 */
const { app, BrowserWindow, ipcMain } = require('electron')
const { appendFileSync, mkdirSync, writeFileSync } = require('node:fs')
const { join } = require('node:path')

const root = join(__dirname, '..')
const outDir = join(root, 'scripts', 'cache')
mkdirSync(outDir, { recursive: true })

// 每次运行使用全新的独立 profile，避免上一轮的 localStorage（历史记录）残留影响断言。
// 注意：这里只新建、不删除任何目录（删除会触发环境的批量删除保护并弹窗）。
const profile = join(outDir, `smoke-profile-${Date.now()}`)
mkdirSync(profile, { recursive: true })
app.setPath('userData', profile)

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))

// 进度写文件，便于卡死时定位（stdout 会被管道缓冲）
const progressLog = join(outDir, 'smoke-progress.log')
writeFileSync(progressLog, '')
const mark = (msg) => {
  appendFileSync(progressLog, `[${new Date().toISOString().slice(11, 19)}] ${msg}\n`)
}
const report = { steps: [], consoleErrors: [], ok: true }

function check(name, condition, detail) {
  report.steps.push({ name, pass: Boolean(condition), detail })
  if (!condition) report.ok = false
  console.log(`${condition ? 'PASS' : 'FAIL'}  ${name}${detail ? '  ' + JSON.stringify(detail) : ''}`)
}

/** 隐藏窗口的合成器不会主动出帧：先微调窗口尺寸强制重绘，再截图 */
async function shot(win, name) {
  const [w, h] = win.getSize()
  win.setSize(w + 2, h + 2)
  await sleep(140)
  win.setSize(w, h)
  await sleep(220)
  const image = await win.webContents.capturePage()
  writeFileSync(join(outDir, `${name}.png`), image.toPNG())
}

const state = (win) =>
  win.webContents.executeJavaScript('JSON.parse(localStorage.getItem("vap.session.v1"))')

const pressSpace = (win) =>
  win.webContents.executeJavaScript(
    `window.dispatchEvent(new KeyboardEvent('keydown', { code: 'Space', key: ' ', bubbles: true }))`
  )

const switchMode = (win, index) =>
  win.webContents.executeJavaScript(
    `document.querySelectorAll('.tab')[${index}].click(); document.querySelector('.tab').blur()`
  )

const text = (win, selector) =>
  win.webContents.executeJavaScript(
    `(() => { const el = document.querySelector(${JSON.stringify(selector)}); return el ? el.textContent.trim() : null })()`
  )

// 冒烟进程只做界面验证：给 preload 暴露的 IPC 提供最小桩，避免无处理器报错
ipcMain.handle('app:info', () => ({ version: 'smoke', platform: process.platform, isPackaged: false }))
ipcMain.handle('config:get', () => ({ alwaysOnTop: true, globalHotkey: null }))
ipcMain.handle('win:alwaysOnTop', (_e, v) => Boolean(v))
ipcMain.handle('win:fullscreen', () => false)
ipcMain.handle('win:isFullscreen', () => false)
ipcMain.handle('hotkey:set', () => ({ ok: true }))
ipcMain.on('win:minimize', () => {})
ipcMain.on('win:toggleMaximize', () => {})
ipcMain.on('win:close', () => {})

async function main() {
  // 看门狗：无论如何 5 分钟内结束，避免无声卡死
  setTimeout(() => {
    mark('TIMEOUT')
    console.error('SMOKE TIMEOUT')
    app.exit(2)
  }, 300000).unref()

  mark('main start')
  const win = new BrowserWindow({
    width: 1180,
    height: 690,
    show: false,
    backgroundColor: '#0b1420',
    webPreferences: {
      preload: join(root, 'out', 'preload', 'index.js'),
      contextIsolation: true,
      nodeIntegration: false,
      backgroundThrottling: false
    }
  })

  win.webContents.on('console-message', (...args) => {
    const event = args[0]
    const level = typeof args[1] === 'number' ? args[1] : event?.level
    const message = typeof args[2] === 'string' ? args[2] : event?.message
    if (level === 'error' || level === 3) report.consoleErrors.push(String(message))
  })
  win.webContents.on('page-error', (err) => report.consoleErrors.push(String(err)))

  await win.loadFile(join(root, 'out', 'renderer', 'index.html'))
  mark('loadFile done')
  await sleep(1500)
  // 隐藏窗口下 CSS 动画时钟不推进：关闭入场动画，让结果区直接呈现最终画面
  await win.webContents.executeJavaScript(
    `(() => { const s = document.createElement('style'); s.textContent = '.result__splash,.name{animation:none!important}'; document.head.appendChild(s) })()`
  )
  await sleep(300)
  await shot(win, '01-idle')
  mark('shot 01-idle')

  const initial = await state(win)
  mark('initial state read')
  check('初始状态：30 位全部启用、0 已用', initial.enabledIds.length === 30 && initial.usedIds.length === 0, {
    enabled: initial.enabledIds.length,
    used: initial.usedIds.length
  })
  check('标题栏五个模式页签', (await win.webContents.executeJavaScript('document.querySelectorAll(".tab").length')) === 5)

  // ---- 旋转选人 ----
  await pressSpace(win)
  await sleep(5200)
  await shot(win, '02-spin')
  let s = await state(win)
  check(
    '旋转选人：产生 1 条记录并标记已用',
    s.usedIds.length === 1 && s.history.length === initial.history.length + 1,
    {
      used: s.usedIds,
      mode: s.history[s.history.length - 1]?.mode
    }
  )
  check('旋转选人：右侧展示抽中特工', (await text(win, '.name')) && (await text(win, '.name')) !== '待选人', {
    name: await text(win, '.name'),
    eyebrow: await text(win, '.eyebrow')
  })
  check('旋转选人：剩余英雄显示 29 / 30', (await text(win, '.meta')).includes('29'), {
    meta: await text(win, '.meta')
  })

  // ---- 三连锁定 ----
  await switchMode(win, 1)
  await sleep(400)
  await pressSpace(win)
  await sleep(1200)
  await shot(win, '03-triple-mid')
  await sleep(3200)
  await shot(win, '04-triple-done')
  s = await state(win)
  check(
    '三连锁定：仅第 3 个候选计入已用与历史',
    s.usedIds.length === 2 && s.history.length === initial.history.length + 2,
    {
      used: s.usedIds,
      mode: s.history[s.history.length - 1]?.mode
    }
  )

  // ---- 摇骰选人 ----
  await switchMode(win, 2)
  await sleep(400)
  await pressSpace(win)
  await sleep(4200)
  await shot(win, '05-dice')
  s = await state(win)
  check('摇骰选人：记录 +1', s.usedIds.length === 3 && s.history[s.history.length - 1]?.mode === 'dice', {
    used: s.usedIds
  })

  // ---- 翻卡选人（SPACE 随机翻）----
  await switchMode(win, 3)
  await sleep(400)
  await pressSpace(win)
  await sleep(1500)
  await shot(win, '06-flip')
  s = await state(win)
  check('翻卡选人：SPACE 翻开一张并计入已用', s.usedIds.length === 4 && s.history[s.history.length - 1]?.mode === 'flip', {
    used: s.usedIds
  })
  // 点选指定卡背
  const clicked = await win.webContents.executeJavaScript(
    `(() => { const cards = [...document.querySelectorAll('.card:not(.card--flipped)')]; if (!cards.length) return null; cards[0].click(); return true })()`
  )
  await sleep(1500)
  s = await state(win)
  check('翻卡选人：点选卡背翻开第 2 张', clicked === true && s.usedIds.length === 5, { used: s.usedIds })

  // ---- 雷达锁定 ----
  await switchMode(win, 4)
  await sleep(400)
  await pressSpace(win)
  await sleep(1800)
  await shot(win, '07-radar-mid')
  await sleep(3200)
  await shot(win, '08-radar-done')
  s = await state(win)
  check('雷达锁定：记录 +1', s.usedIds.length === 6 && s.history[s.history.length - 1]?.mode === 'radar', {
    used: s.usedIds
  })

  // ---- 跨模式不重复 ----
  check('跨模式连续不重复（6 局互不相同）', new Set(s.usedIds).size === 6, { used: s.usedIds })
  check('剩余英雄 24 / 30', (await text(win, '.meta')).includes('24'), { meta: await text(win, '.meta') })
  check('第 06 局', (await text(win, '.meta__round')).includes('06'), {
    round: await text(win, '.meta__round')
  })

  // ---- 动画重入保护 ----
  await switchMode(win, 0)
  await sleep(300)
  await pressSpace(win)
  await sleep(200)
  await pressSpace(win)
  await pressSpace(win)
  await sleep(5200)
  s = await state(win)
  check('动画期间连按 SPACE 只产生一条记录', s.usedIds.length === 7, { used: s.usedIds })

  // ---- 弹窗 ----
  await win.webContents.executeJavaScript(`document.querySelectorAll('.tbtn')[0].click()`)
  await sleep(500)
  await shot(win, '09-pool')
  check('英雄池弹窗打开', (await text(win, '.modal__title'))?.includes('英雄池'))
  await win.webContents.executeJavaScript(`document.querySelector('.modal__close').click()`)
  await sleep(300)

  await win.webContents.executeJavaScript(
    `[...document.querySelectorAll('.btn--ghost')].find(b => b.textContent.includes('选人记录')).click()`
  )
  await sleep(500)
  await shot(win, '10-history')
  check('选人记录弹窗打开', (await text(win, '.modal__title'))?.includes('选人记录'))
  await win.webContents.executeJavaScript(`document.querySelector('.modal__close').click()`)
  await sleep(300)

  // ---- 重置本轮 ----
  const historyBeforeReset = (await state(win)).history.length
  await win.webContents.executeJavaScript(
    `[...document.querySelectorAll('.btn--ghost')].find(b => b.textContent.includes('重置本轮')).click()`
  )
  await sleep(600)
  s = await state(win)
  check('重置本轮：已用清空、历史保留', s.usedIds.length === 0 && s.history.length === historyBeforeReset, {
    used: s.usedIds.length,
    history: s.history.length
  })
  await shot(win, '11-after-reset')

  mark('all steps done')
  check('运行期间无控制台错误', report.consoleErrors.length === 0, report.consoleErrors.slice(0, 5))

  writeFileSync(join(outDir, 'smoke-report.json'), JSON.stringify(report, null, 2))
  console.log(report.ok ? '\nALL PASS' : '\nHAS FAILURES')
  app.exit(report.ok ? 0 : 1)
}

app.whenReady().then(main).catch((err) => {
  console.error(err)
  app.exit(1)
})
