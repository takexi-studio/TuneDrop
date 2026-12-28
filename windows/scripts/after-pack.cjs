const fs = require('node:fs')
const path = require('node:path')
const ResEdit = require('resedit')

/**
 * Pure-JS Windows PE resource patcher (icon + VersionInfo) that works on macOS ARM64
 * without requiring Wine or rcedit.
 */
exports.default = async function afterPack(context) {
  if (context.electronPlatformName !== 'win32') return

  const exeName = `${context.packager.appInfo.productFilename}.exe`
  const exePath = path.join(context.appOutDir, exeName)
  const icoPath = path.resolve(context.packager.projectDir, 'build', 'icon.ico')

  if (!fs.existsSync(exePath)) {
    console.warn(`[afterPack] Executable not found at ${exePath}, skipping PE resource patch.`)
    return
  }
  if (!fs.existsSync(icoPath)) {
    console.warn(`[afterPack] Icon not found at ${icoPath}, skipping PE resource patch.`)
    return
  }

  console.log(`[afterPack] Patching Windows PE icon & metadata into ${exePath}...`)

  const exeData = fs.readFileSync(exePath)
  const exe = ResEdit.NtExecutable.from(exeData, { ignoreCert: true })
  const res = ResEdit.NtExecutableResource.from(exe)

  // 1. Replace Icon Group (ID 1 is Electron's default main app icon)
  const iconFile = ResEdit.Data.IconFile.from(fs.readFileSync(icoPath))
  const iconGroups = ResEdit.Resource.IconGroupEntry.fromEntries(res.entries)
  const targetIconGroupID = iconGroups.length > 0 ? iconGroups[0].id : 1
  const targetLang = iconGroups.length > 0 ? iconGroups[0].lang : 1033

  ResEdit.Resource.IconGroupEntry.replaceIconsForResource(
    res.entries,
    targetIconGroupID,
    targetLang,
    iconFile.icons.map((icon) => icon.data)
  )

  // 2. Update Windows VersionInfo metadata
  const viList = ResEdit.Resource.VersionInfo.fromEntries(res.entries)
  if (viList.length > 0) {
    const vi = viList[0]
    const verStr = context.packager.appInfo.version || '2.0.0'
    const parts = verStr.split('.').map((n) => parseInt(n, 10) || 0)
    const [major = 2, minor = 0, patch = 0, build = 0] = parts

    vi.setFileVersion(major, minor, patch, build, targetLang)
    vi.setProductVersion(major, minor, patch, build, targetLang)
    vi.setStringValues(
      { lang: targetLang, codepage: 1200 },
      {
        ProductName: 'TuneDrop',
        FileDescription: 'TuneDrop — Audiophile Audio & Video Downloader',
        CompanyName: 'TuneDrop Studio',
        LegalCopyright: 'Copyright © 2026 TuneDrop Studio',
        OriginalFilename: exeName,
        InternalName: 'TuneDrop',
      }
    )
    vi.outputToResourceEntries(res.entries)
  }

  res.outputResource(exe)
  const outBuf = Buffer.from(exe.generate())
  fs.writeFileSync(exePath, outBuf)
  console.log(`[afterPack] Successfully patched icon & VersionInfo (${outBuf.length} bytes).`)
}
