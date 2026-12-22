# Adobe Photoshop automation through COM (Photoshop.Application). Photoshop must be installed (2021 / CC and newer tested).
# If Photoshop is not installed, use image.ps1 make-thumb (pure GDI+, no Photoshop needed).
#
#   photoshop.ps1 info
#   photoshop.ps1 open      -Image "C:\photo.jpg"                          (opens it in the Photoshop GUI; ask the user first)
#   photoshop.ps1 make-thumb -Image "C:\bg.jpg" -Title "Video title" [-Subtitle "episode 12"] [-OutFile "C:\thumb.jpg"]
#                            [-Width 1280] [-Height 720] [-Quality 92] [-Accent "#22d3ee"]
#
# make-thumb builds a YouTube preview in Photoshop: background cover-crop, smooth gradient shade, accent bar,
# bold wrapped title and subtitle, exported as JPG. It only closes the document it created itself.
param(
    [Parameter(Position = 0, Mandatory = $true)]
    [ValidateSet('info', 'open', 'make-thumb')]
    [string]$Action,
    [string]$Image,
    [string]$OutFile,
    [string]$Title = '',
    [string]$Subtitle = '',
    [int]$Width = 1280,
    [int]$Height = 720,
    [int]$Quality = 92,
    [string]$Accent = '#22d3ee'
)

. (Join-Path $PSScriptRoot 'common.ps1')

function ConvertTo-JsLiteral([string]$s) {
    if ($null -eq $s) { return "''" }
    $e = $s.Replace('\', '\\').Replace("'", "\'").Replace("`r", '\r').Replace("`n", '\n')
    return "'" + $e + "'"
}

function Get-Photoshop {
    try { return (New-Object -ComObject Photoshop.Application) }
    catch { throw "Adobe Photoshop COM is not available ($($_.Exception.Message)). Install Photoshop, or use image.ps1 make-thumb (GDI+ fallback)." }
}

if ($Action -eq 'info') {
    $wasRunning = [bool](Get-Process -Name Photoshop -ErrorAction SilentlyContinue)
    $psApp = Get-Photoshop
    $ver = [string]$psApp.Version
    $docs = 0
    try { $docs = [int]$psApp.Documents.Count } catch { }
    $path = ''
    try { $path = [string]$psApp.Path } catch { }
    if (-not $wasRunning) { try { $psApp.Quit() } catch { } }
    Write-JsonResult ([pscustomobject]@{ action = 'info'; available = $true; version = $ver; wasRunning = $wasRunning; openDocuments = $docs; path = $path })
}
elseif ($Action -eq 'open') {
    if (-not $Image -or -not (Test-Path -LiteralPath $Image)) { throw "Image not found: $Image" }
    $full = [System.IO.Path]::GetFullPath($Image)
    $wasRunning = [bool](Get-Process -Name Photoshop -ErrorAction SilentlyContinue)
    $psApp = Get-Photoshop
    $jsx = "app.displayDialogs = DialogModes.NO; var d = app.open(new File(" + (ConvertTo-JsLiteral $full) + ")); d.name + '|' + d.width.as('px') + 'x' + d.height.as('px');"
    $res = [string]$psApp.DoJavaScript($jsx)
    Write-JsonResult ([pscustomobject]@{ action = 'open'; opened = $true; result = $res; photoshopStarted = (-not $wasRunning) })
}
elseif ($Action -eq 'make-thumb') {
    if (-not $Image -or -not (Test-Path -LiteralPath $Image)) { throw "make-thumb requires -Image <existing file>." }
    if ($Width -lt 320 -or $Height -lt 180) { throw '-Width/-Height are too small (YouTube uses 1280x720).' }
    if ($Quality -lt 1 -or $Quality -gt 100) { throw '-Quality must be 1..100.' }
    $imgFull = [System.IO.Path]::GetFullPath($Image)
    if (-not $OutFile) {
        $d = Join-Path $env:TEMP 'opencode\media\thumbs'
        if (-not (Test-Path -LiteralPath $d)) { [void](New-Item -ItemType Directory -Path $d -Force) }
        $OutFile = Join-Path $d ('thumb-ps-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.jpg')
    }
    $outFull = [System.IO.Path]::GetFullPath($OutFile)
    $outDir = Split-Path -Parent $outFull
    if ($outDir -and -not (Test-Path -LiteralPath $outDir)) { [void](New-Item -ItemType Directory -Path $outDir -Force) }

    $hex = $Accent.TrimStart('#')
    if ($hex.Length -eq 3) { $hex = '' + $hex[0] + $hex[0] + $hex[1] + $hex[1] + $hex[2] + $hex[2] }
    if ($hex -notmatch '^[0-9a-fA-F]{6}$') { throw '-Accent must be a hex color like #22d3ee.' }
    $ar = [Convert]::ToInt32($hex.Substring(0, 2), 16); $ag = [Convert]::ToInt32($hex.Substring(2, 2), 16); $ab = [Convert]::ToInt32($hex.Substring(4, 2), 16)
    $m = [int]($Width * 0.05)
    $bottom = [int]($Height * 0.075)

    # Smooth RGBA gradient overlay (transparent top -> dark bottom, plus a soft top shade) rendered with GDI+ and
    # composited in Photoshop as one layer. This avoids dozens of band layers and looks clean on any background.
    $gradPath = Join-Path $env:TEMP ('sc-grad-' + [guid]::NewGuid().ToString('N').Substring(0, 10) + '.png')
    try {
        $gbmp = [System.Drawing.Bitmap]::new($Width, $Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $gg = [System.Drawing.Graphics]::FromImage($gbmp)
        try {
            $gg.Clear([System.Drawing.Color]::FromArgb(0, 0, 0, 0))
            # One full-canvas gradient so GDI+ wrap-around artifacts stay outside the image (no visible seam).
            $rect = [System.Drawing.Rectangle]::new(0, 0, $Width, $Height)
            $br = [System.Drawing.Drawing2D.LinearGradientBrush]::new($rect, [System.Drawing.Color]::FromArgb(0, 4, 7, 16), [System.Drawing.Color]::FromArgb(232, 4, 7, 16), [System.Drawing.Drawing2D.LinearGradientMode]::Vertical)
            $stops = @(
                @{ p = 0.00; a = 90.0 },
                @{ p = 0.13; a = 30.0 },
                @{ p = 0.22; a = 0.0 },
                @{ p = 0.40; a = 0.0 },
                @{ p = 0.52; a = 26.0 },
                @{ p = 0.64; a = 70.0 },
                @{ p = 0.76; a = 118.0 },
                @{ p = 0.88; a = 168.0 },
                @{ p = 1.00; a = 232.0 }
            )
            $cb = [System.Drawing.Drawing2D.ColorBlend]::new($stops.Count)
            $pos = New-Object 'single[]' $stops.Count; $cols = New-Object 'System.Drawing.Color[]' $stops.Count
            for ($i = 0; $i -lt $stops.Count; $i++) {
                $pos[$i] = [single]$stops[$i].p
                $cols[$i] = [System.Drawing.Color]::FromArgb([int]$stops[$i].a, 4, 7, 16)
            }
            $cb.Positions = $pos; $cb.Colors = $cols
            $br.InterpolationColors = $cb
            $gg.FillRectangle($br, $rect); $br.Dispose()
        } finally { $gg.Dispose() }
        $gbmp.Save($gradPath, [System.Drawing.Imaging.ImageFormat]::Png); $gbmp.Dispose()
    } catch { if ($gbmp) { $gbmp.Dispose() }; throw }

    $wasRunning = [bool](Get-Process -Name Photoshop -ErrorAction SilentlyContinue)
    $psApp = Get-Photoshop

    $jsx = @'
(function () {
    app.displayDialogs = DialogModes.NO;
    var oldRuler = app.preferences.rulerUnits;
    var oldType = app.preferences.typeUnits;
    app.preferences.rulerUnits = Units.PIXELS;
    app.preferences.typeUnits = TypeUnits.POINTS;
    var W = __W__, H = __H__, M = __M__, BOTTOM = __BOTTOM__;
    var Q = __Q__, OUT = __OUT__, BG = __BG__, GRAD = __GRAD__;
    var TITLE = __TITLE__, SUBTITLE = __SUB__, HAS_TITLE = __HAS_TITLE__, HAS_SUB = __HAS_SUB__;
    var AR = __AR__, AG = __AG__, AB = __AB__;
    var doc = null;
    try {
        doc = app.open(new File(BG));
        if (doc.mode != DocumentMode.RGB) doc.changeMode(ChangeMode.RGB);
        // 72 dpi so point sizes map 1:1 to pixels (source photos may be 300 dpi).
        doc.resizeImage(undefined, undefined, 72, ResampleMethod.NONE);
        var iw = doc.width.as('px'), ih = doc.height.as('px');
        var scale = Math.max(W / iw, H / ih);
        if (Math.abs(scale - 1) > 0.001) {
            doc.resizeImage(UnitValue(Math.ceil(iw * scale), 'px'), UnitValue(Math.ceil(ih * scale), 'px'), null, ResampleMethod.BICUBIC);
        }
        var nw = doc.width.as('px'), nh = doc.height.as('px');
        var cx = Math.round((nw - W) / 2), cy = Math.round((nh - H) / 2);
        doc.crop([UnitValue(cx, 'px'), UnitValue(cy, 'px'), UnitValue(cx + W, 'px'), UnitValue(cy + H, 'px')]);
        if (doc.activeLayer.isBackgroundLayer) { try { doc.activeLayer.isBackgroundLayer = false; } catch (e1) { } }

        // Smooth gradient overlay layer.
        var gdoc = app.open(new File(GRAD));
        gdoc.activeLayer.duplicate(doc, ElementPlacement.PLACEATBEGINNING);
        gdoc.close(SaveOptions.DONOTSAVECHANGES);
        app.activeDocument = doc;

        function solid(r, g, b) { var c = new SolidColor(); c.rgb.red = r; c.rgb.green = g; c.rgb.blue = b; return c; }
        function pickFont(candidates) {
            for (var k = 0; k < candidates.length; k++) {
                try { if (app.fonts.getByName(candidates[k])) return candidates[k]; } catch (e) { }
            }
            return candidates[candidates.length - 1];
        }
        var boldFont = pickFont(['SegoeUI-Bold', 'Arial-BoldMT', 'Helvetica-Bold', 'MyriadPro-Bold']);
        var regFont = pickFont(['SegoeUI', 'ArialMT', 'Helvetica', 'MyriadPro-Regular']);

        function estLines(s, size, maxW) {
            var cpl = Math.max(8, Math.floor(maxW / (size * 0.54)));
            var total = 0, paras = String(s).split(/\r?\n/);
            for (var p = 0; p < paras.length; p++) total += Math.max(1, Math.ceil(paras[p].length / cpl));
            return total;
        }
        var titleSize = Math.round(W * 0.052), subSize = Math.round(W * 0.026);
        var titleH = HAS_TITLE ? Math.round(estLines(TITLE, titleSize, W - 2 * M) * titleSize * 1.14) : 0;
        var subH = HAS_SUB ? Math.round(estLines(SUBTITLE, subSize, W - 2 * M) * subSize * 1.35) : 0;
        var gap = (HAS_TITLE && HAS_SUB) ? 14 : 0;
        var barH = Math.max(4, Math.round(W * 0.006));
        var y = H - BOTTOM - titleH - gap - subH + Math.round(titleSize * 0.14);

        if (HAS_TITLE) {
            // Accent bar above the title.
            var bar = doc.artLayers.add();
            bar.name = 'sc-accent';
            doc.selection.select([[M, y - barH - 14], [M + Math.round(W * 0.055), y - barH - 14], [M + Math.round(W * 0.055), y - 14], [M, y - 14]]);
            doc.selection.fill(solid(AR, AG, AB), ColorBlendMode.NORMAL, 100, false);
            doc.selection.deselect();

            var tl = doc.artLayers.add();
            tl.kind = LayerKind.TEXT;
            tl.name = 'sc-title';
            var ti = tl.textItem;
            ti.kind = TextType.PARAGRAPHTEXT;
            ti.font = boldFont;
            ti.size = UnitValue(titleSize, 'pt');
            ti.useAutoLeading = false;
            ti.leading = UnitValue(titleSize * 1.14, 'pt');
            ti.position = [UnitValue(M, 'px'), UnitValue(y, 'px')];
            ti.width = UnitValue(W - 2 * M, 'px');
            ti.height = UnitValue(titleH + 40, 'px');
            ti.contents = TITLE;
            ti.color = solid(255, 255, 255);
            ti.antiAliasMethod = AntiAlias.SHARP;
            // Drop shadow layer style.
            try {
                var desc = new ActionDescriptor();
                var ref = new ActionReference(); ref.putProperty(charIDToTypeID('Prpr'), charIDToTypeID('Lefx')); ref.putEnumerated(charIDToTypeID('Lyr '), charIDToTypeID('Ordn'), charIDToTypeID('Trgt'));
                desc.putReference(charIDToTypeID('null'), ref);
                var fx = new ActionDescriptor(); fx.putUnitDouble(charIDToTypeID('Scl '), charIDToTypeID('#Prc'), 100);
                var ds = new ActionDescriptor(); ds.putBoolean(charIDToTypeID('enab'), true); ds.putBoolean(stringIDToTypeID('present'), true); ds.putBoolean(stringIDToTypeID('showInDialog'), true);
                ds.putEnumerated(charIDToTypeID('Md  '), charIDToTypeID('BlnM'), charIDToTypeID('Mltp'));
                var col = new ActionDescriptor(); col.putDouble(charIDToTypeID('Rd  '), 0); col.putDouble(charIDToTypeID('Grn '), 0); col.putDouble(charIDToTypeID('Bl  '), 0);
                ds.putObject(charIDToTypeID('Clr '), charIDToTypeID('RGBC'), col);
                ds.putUnitDouble(charIDToTypeID('Opct'), charIDToTypeID('#Prc'), 70);
                ds.putBoolean(charIDToTypeID('uglg'), false);
                ds.putUnitDouble(charIDToTypeID('lagl'), charIDToTypeID('#Ang'), 90);
                ds.putUnitDouble(charIDToTypeID('Dstn'), charIDToTypeID('#Pxl'), 3);
                ds.putUnitDouble(charIDToTypeID('Ckmt'), charIDToTypeID('#Pxl'), 0);
                ds.putUnitDouble(charIDToTypeID('blur'), charIDToTypeID('#Pxl'), 6);
                fx.putObject(charIDToTypeID('DrSh'), charIDToTypeID('DrSh'), ds);
                desc.putObject(charIDToTypeID('T   '), charIDToTypeID('Lefx'), fx);
                executeAction(charIDToTypeID('setd'), desc, DialogModes.NO);
            } catch (e2) { }
        }
        if (HAS_SUB) {
            var sy = H - BOTTOM - subH + Math.round(subSize * 0.3);
            var sl = doc.artLayers.add();
            sl.kind = LayerKind.TEXT;
            sl.name = 'sc-subtitle';
            var si = sl.textItem;
            si.kind = TextType.PARAGRAPHTEXT;
            si.font = regFont;
            si.size = UnitValue(subSize, 'pt');
            si.useAutoLeading = false;
            si.leading = UnitValue(subSize * 1.35, 'pt');
            si.position = [UnitValue(M, 'px'), UnitValue(sy, 'px')];
            si.width = UnitValue(W - 2 * M, 'px');
            si.height = UnitValue(subH + 30, 'px');
            si.contents = SUBTITLE;
            si.color = solid(226, 232, 240);
            si.antiAliasMethod = AntiAlias.SHARP;
        }

        var jpg = new JPEGSaveOptions();
        jpg.quality = Math.max(1, Math.min(12, Math.round(Q / 100 * 12)));
        jpg.embedColorProfile = true;
        jpg.formatOptions = FormatOptions.STANDARDBASELINE;
        doc.saveAs(new File(OUT), jpg, true, Extension.LOWERCASE);
        var outW = Math.round(doc.width.as('px')), outH = Math.round(doc.height.as('px'));
        var usedFonts = boldFont + '/' + regFont;
        doc.close(SaveOptions.DONOTSAVECHANGES);
        doc = null;
        app.preferences.rulerUnits = oldRuler;
        app.preferences.typeUnits = oldType;
        return 'OK|' + outW + '|' + outH + '|' + usedFonts;
    } catch (err) {
        try { if (doc) doc.close(SaveOptions.DONOTSAVECHANGES); } catch (e3) { }
        try { app.preferences.rulerUnits = oldRuler; app.preferences.typeUnits = oldType; } catch (e4) { }
        return 'ERR|' + err.message + '|line ' + err.line;
    }
})();
'@
    $jsx = $jsx.Replace('__W__', [string]$Width).Replace('__H__', [string]$Height).Replace('__M__', [string]$m).Replace('__BOTTOM__', [string]$bottom)
    $jsx = $jsx.Replace('__Q__', [string]$Quality).Replace('__OUT__', (ConvertTo-JsLiteral $outFull)).Replace('__BG__', (ConvertTo-JsLiteral $imgFull)).Replace('__GRAD__', (ConvertTo-JsLiteral $gradPath))
    $jsx = $jsx.Replace('__TITLE__', (ConvertTo-JsLiteral $Title)).Replace('__SUB__', (ConvertTo-JsLiteral $Subtitle))
    $jsx = $jsx.Replace('__HAS_TITLE__', $(if ($Title) { 'true' } else { 'false' })).Replace('__HAS_SUB__', $(if ($Subtitle) { 'true' } else { 'false' }))
    $jsx = $jsx.Replace('__AR__', [string]$ar).Replace('__AG__', [string]$ag).Replace('__AB__', [string]$ab)

    try {
        $res = [string]$psApp.DoJavaScript($jsx)
    }
    finally {
        Remove-Item -LiteralPath $gradPath -Force -ErrorAction SilentlyContinue
        if (-not $wasRunning) { try { $psApp.Quit() } catch { } }
    }
    if ($res -notmatch '^OK\|') { throw "Photoshop thumbnail failed: $res" }
    $parts = $res -split '\|'
    Write-JsonResult ([pscustomobject]@{
            action           = 'make-thumb'
            engine           = 'photoshop'
            photoshopVersion = [string]$psApp.Version
            path             = $outFull
            width            = [int]$parts[1]
            height           = [int]$parts[2]
            bytes            = (Get-Item -LiteralPath $outFull).Length
            fonts            = $parts[3]
            title            = $Title
            subtitle         = $Subtitle
        })
}
