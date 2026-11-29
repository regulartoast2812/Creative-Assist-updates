# Creative Assist for Windows: installs it, or updates it to the newest release. In PowerShell:
#
#   irm https://raw.githubusercontent.com/regulartoast2812/Creative-Assist-updates/main/install.ps1 | iex
#
# Running it again updates the app. Your settings and work are kept: they live in %APPDATA%\Creative Assist App, not in
# the app's folder. Nothing here needs administrator rights, except Microsoft's .NET 8 Desktop Runtime if it's missing
# (After Effects' Quick Controls need it): Windows asks for permission for that one.
#
# Written in the private Creative Assist repo (distribution/install.ps1) and copied into the public updates repo by
# app/tools/release.mjs; app/tests/release.checks.ts runs it against a stand-in release.
& {
  $ErrorActionPreference = 'Stop'
  $ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest is many times slower with its progress bar
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

  $repo = 'regulartoast2812/Creative-Assist-updates'
  $asset = 'Creative-Assist-windows-x64.zip'
  $target = if ($env:CA_INSTALL_DIR) { $env:CA_INSTALL_DIR } else { Join-Path $env:LOCALAPPDATA 'Programs\Creative Assist App' }
  $work = Join-Path ([IO.Path]::GetTempPath()) ('creative-assist-install-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))

  function Step($text) { Write-Host "  $text" }
  function Stop-Install($text) { Write-Host ''; Write-Host $text -ForegroundColor Yellow; throw 'creative-assist-stopped' }

  try {
    Write-Host ''
    Write-Host 'Creative Assist' -ForegroundColor Cyan
    if (-not [Environment]::Is64BitOperatingSystem) { Stop-Install 'Creative Assist needs 64-bit Windows.' }

    # Its files can't be replaced while it runs.
    $open = @(Get-Process -Name 'Creative Assist' -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path -like "$target\*" })
    if ($open.Count -gt 0) {
      Stop-Install "Creative Assist is open. Quit it first (right-click its icon in the taskbar, then Close window), then run this again."
    }

    # A full build made from the source (the developer's own, no edition.json) is never replaced by a release: the
    # install command run by mistake on the developer's computer would swap it for the Sage + Edie edition.
    if ((Test-Path (Join-Path $target 'Creative Assist.exe')) -and -not (Test-Path (Join-Path $target 'resources\app\edition.json')) -and -not $env:CA_REPLACE_FULL) {
      Stop-Install "$target holds a full build of Creative Assist made from its source, so it's left as it is. To try a release on this computer, set CA_INSTALL_DIR to another folder first."
    }

    New-Item -ItemType Directory -Force $work | Out-Null
    $zip = Join-Path $work $asset
    if ($env:CA_INSTALL_FROM) {
      # A release on disk (the checks): the zip and its .sha256 beside it.
      Copy-Item $env:CA_INSTALL_FROM $zip
      $expected = (Get-Content "$($env:CA_INSTALL_FROM).sha256" -Raw).Trim().Split(' ')[0]
      $release = 'from ' + $env:CA_INSTALL_FROM
    } else {
      Step 'Finding the newest release...'
      $headers = @{ 'User-Agent' = 'Creative-Assist-installer'; 'Accept' = 'application/vnd.github+json' }
      $releases = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases?per_page=30" -Headers $headers
      # Newest first; a release made on the Mac alone has no Windows zip, so the newest one that has it.
      $pick = $null
      foreach ($r in $releases) {
        if ($r.draft -or $r.prerelease) { continue }
        $a = $r.assets | Where-Object { $_.name -eq $asset } | Select-Object -First 1
        $s = $r.assets | Where-Object { $_.name -eq "$asset.sha256" } | Select-Object -First 1
        if ($a -and $s) { $pick = @{ release = $r; zip = $a; sha = $s }; break }
      }
      if (-not $pick) { Stop-Install "There's no Windows release yet. Ask whoever sent you this for one." }
      $release = $pick.release.name
      $mb = [Math]::Round($pick.zip.size / 1MB)
      Step "Downloading $release ($mb MB)..."
      Invoke-WebRequest -Uri $pick.zip.browser_download_url -OutFile $zip -Headers $headers -UseBasicParsing
      Invoke-WebRequest -Uri $pick.sha.browser_download_url -OutFile "$zip.sha256" -Headers $headers -UseBasicParsing
      $expected = (Get-Content "$zip.sha256" -Raw).Trim().Split(' ')[0]
    }

    $actual = (Get-FileHash $zip -Algorithm SHA256).Hash
    if ($actual -ne $expected.ToUpper()) { Stop-Install "The download didn't match the release (it may have been cut short). Nothing was changed; run this again." }

    Step 'Unpacking...'
    $unpacked = Join-Path $work 'unpacked'
    Expand-Archive -Path $zip -DestinationPath $unpacked -Force
    $app = Join-Path $unpacked 'Creative Assist'
    if (-not (Test-Path (Join-Path $app 'Creative Assist.exe'))) { Stop-Install "The release doesn't hold Creative Assist.exe. Nothing was changed." }

    # The old copy is set aside first and put back if the new one can't go in, so a failure never leaves no app.
    $old = "$target.old"
    if (Test-Path $old) { Remove-Item $old -Recurse -Force }
    New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
    $had = Test-Path $target
    if ($had) { Rename-Item $target (Split-Path $old -Leaf) }
    try { Move-Item $app $target }
    catch {
      if (Test-Path $target) { Remove-Item $target -Recurse -Force -ErrorAction SilentlyContinue }
      if ($had) { Rename-Item $old (Split-Path $target -Leaf) }
      throw
    }
    if ($had) { Remove-Item $old -Recurse -Force -ErrorAction SilentlyContinue }
    $exe = Join-Path $target 'Creative Assist.exe'

    if (-not $env:CA_NO_SHORTCUT) {
      $link = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Creative Assist.lnk'
      $s = (New-Object -ComObject WScript.Shell).CreateShortcut($link)
      $s.TargetPath = $exe; $s.WorkingDirectory = $target; $s.Save()
    }

    # After Effects' Quick Controls (AE FX) are a .NET 8 program. Everything else runs without it.
    if (-not $env:CA_SKIP_DOTNET) {
      $roots = @("$env:ProgramFiles\dotnet", "$env:LOCALAPPDATA\Microsoft\dotnet")
      $have = $roots | Where-Object { Test-Path "$_\shared\Microsoft.WindowsDesktop.App" } |
        ForEach-Object { Get-ChildItem "$_\shared\Microsoft.WindowsDesktop.App" -Directory } | Where-Object { $_.Name -like '8.*' }
      if (-not $have) {
        $winget = Get-Command winget -ErrorAction SilentlyContinue
        if ($winget) {
          Step "Installing Microsoft's .NET 8 Desktop Runtime (After Effects' Quick Controls need it; Windows asks for permission)..."
          & winget install --id Microsoft.DotNet.DesktopRuntime.8 --exact --silent --accept-package-agreements --accept-source-agreements | Out-Null
        } else {
          Step "After Effects' Quick Controls need Microsoft's .NET 8 Desktop Runtime: https://dotnet.microsoft.com/download/dotnet/8.0 (Desktop Runtime, x64)."
        }
      }
    }

    Write-Host ''
    Write-Host "Installed $release in $target" -ForegroundColor Green
    Write-Host '  Open it from Start: Creative Assist. Run the same command again to update it.'
    if (-not $env:CA_NO_LAUNCH) { Start-Process $exe -WorkingDirectory $target }
  }
  catch {
    if ($_.Exception.Message -ne 'creative-assist-stopped') {
      Write-Host ''
      Write-Host "The install stopped: $($_.Exception.Message)" -ForegroundColor Red
      Write-Host '  Nothing you had was removed. Run the command again, or send this message to whoever sent you the link.'
    }
  }
  finally {
    if (Test-Path $work) { Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue }
  }
}
