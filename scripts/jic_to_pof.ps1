<#
.SYNOPSIS
  Builds a Cyclone II .pof WITH game ROMs from the *_roms.jic of the same version.

.DESCRIPTION
  quartus_cpf 13.0sp1 refuses a .pof with a hex block (any mode), so the ROM flash image
  for Cyclone II only exists as .jic. Both files share the Altera packet format:
    "POF\0"/"JIC\0" + 8 bytes, then packets  u16 tag, u32 length, body
  The flash image (12-byte header + 512 KByte EPCS4 contents) is tag 17 in the .pof and
  tag 28 in the .jic; the last packet (tag 8) holds a CRC-16/X-25 (poly 0x8408 reflected,
  init/xorout 0xFFFF) over every byte of the file before the CRC value itself.

  The .pof also describes its page in tag 26 ("Page_0 <start> <length in bits>"), and the
  Programmer relies on that length. The bitstream in the .jic is UNCOMPRESSED (1.27 MBit,
  up to 0x026A0F), the one in the release .pof is compressed (0.7 MBit, up to 0x15323).
  Up to 12.12.2026 this script took the release .pof as template: the result carried the
  page length of the compressed bitstream with the uncompressed one inside, and the
  Programmer stopped with 'fail' at 16 % (0xA9A84 bits = 16 % of the EPCS4).

  So the template is now made here: quartus_cpf 13.0sp1 converts the .sof of the same
  version into an uncompressed EPCS4 .pof (no hex block - that one it accepts). The script
  checks that this bitstream is byte for byte the one in the .jic, swaps in the flash
  image of the .jic (bitstream plus game ROMs from 030000h) and fixes the CRC.
  The Programmer also writes only the range of that page. With the bitstream length
  there the game ROMs from 030000h stayed erased: boot with SD card fine, without card
  error 8 (found 14.12.2026). So Page_0 is now stretched over the whole EPCS4
  (0x400000 bits). Hardware tested 14.12.2026 with v1.31: boots without SD card.

  The output contains copyrighted game ROMs: name it *_roms.pof (git-ignored).

.PARAMETER Jic
  The *_roms.jic (willfa7_roms.cof in variants\cyclone_ii).

.PARAMETER Sof
  The .sof the .jic was made from. Default: variants\cyclone_ii\output_files\WillFA7.sof.
  A .sof of another build is refused (bitstream differs).

.PARAMETER Out
  The .pof to write.

.EXAMPLE
  scripts\jic_to_pof.ps1 -Jic bin\Cyclone_II\willfa7_v131_roms.jic `
                         -Out bin\Cyclone_II\willfa7_v131_roms.pof
#>
param(
    [Parameter(Mandatory)] [string] $Jic,
    [string] $Sof = (Join-Path $PSScriptRoot '..\variants\cyclone_ii\output_files\WillFA7.sof'),
    [Parameter(Mandatory)] [string] $Out
)
$ErrorActionPreference = 'Stop'
$cpf = 'C:\altera\13.0sp1\quartus\bin64\quartus_cpf.exe'

function Read-Packets([byte[]] $d) {
    $list = @()
    $p = 12
    while ($p -lt $d.Length) {
        $tag = [BitConverter]::ToUInt16($d, $p)
        $len = [BitConverter]::ToUInt32($d, $p + 2)
        $list += [pscustomobject]@{ Tag = $tag; Pos = $p; Len = [int]$len }
        $p += 6 + $len
    }
    if ($p -ne $d.Length) { throw "Packet structure does not end at file end" }
    return $list
}

function Get-Crc16X25([byte[]] $d, [int] $count) {
    $c = 0xFFFF
    for ($i = 0; $i -lt $count; $i++) {
        $c = $c -bxor $d[$i]
        for ($k = 0; $k -lt 8; $k++) {
            if ($c -band 1) { $c = ($c -shr 1) -bxor 0x8408 } else { $c = $c -shr 1 }
        }
    }
    return ($c -bxor 0xFFFF)
}

function Test-Crc([byte[]] $d, $packets, [string] $name) {
    $crcPkt = $packets | Where-Object Tag -eq 8 | Select-Object -Last 1
    $want = [BitConverter]::ToUInt16($d, $crcPkt.Pos + 6)
    $got  = Get-Crc16X25 $d ($crcPkt.Pos + 6)
    if ($want -ne $got) { throw ("{0}: CRC mismatch (file {1:X4}, computed {2:X4})" -f $name, $want, $got) }
    return $crcPkt
}

# --- template: uncompressed EPCS4 .pof from the .sof, made by quartus_cpf 13.0sp1 ---
if (-not (Test-Path $cpf)) { throw "quartus_cpf 13.0sp1 not found: $cpf" }
$sofPath = (Resolve-Path $Sof).Path
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("jic_to_pof_" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
    Copy-Item $sofPath (Join-Path $tmp 'bitstream.sof')
    $cof = @'
<?xml version="1.0" encoding="US-ASCII" standalone="yes"?>
<cof>
	<eprom_name>EPCS4</eprom_name>
	<output_filename>template.pof</output_filename>
	<n_pages>1</n_pages>
	<width>1</width>
	<mode>7</mode>
	<sof_data>
		<user_name>Page_0</user_name>
		<page_flags>1</page_flags>
		<bit0>
			<sof_filename>bitstream.sof</sof_filename>
		</bit0>
	</sof_data>
	<version>5</version>
	<create_cvp_file>0</create_cvp_file>
	<options>
	</options>
</cof>
'@
    [IO.File]::WriteAllText((Join-Path $tmp 'template.cof'), $cof, (New-Object Text.UTF8Encoding($false)))
    Push-Location $tmp
    try { $log = & $cpf -c template.cof } finally { Pop-Location }
    if ($LASTEXITCODE -ne 0) { $log | Write-Host; throw "quartus_cpf failed (exit $LASTEXITCODE)" }
    $td = [IO.File]::ReadAllBytes((Join-Path $tmp 'template.pof'))
} finally {
    Remove-Item -Recurse -Force $tmp
}

$jd = [IO.File]::ReadAllBytes((Resolve-Path $Jic))
if ([Text.Encoding]::ASCII.GetString($jd, 0, 3) -ne 'JIC') { throw "$Jic is not a .jic" }
if ([Text.Encoding]::ASCII.GetString($td, 0, 3) -ne 'POF') { throw "template is not a .pof" }

$jp = Read-Packets $jd
$tp = Read-Packets $td
[void](Test-Crc $jd $jp $Jic)          # both inputs must be intact
$tCrc = Test-Crc $td $tp 'template'

$jImg = $jp | Where-Object Tag -eq 28
$tImg = $tp | Where-Object Tag -eq 17
if (-not $jImg -or -not $tImg) { throw "Flash image packet missing (jic tag 28 / pof tag 17)" }
if ($jImg.Len -ne $tImg.Len) { throw "Flash image size differs: jic $($jImg.Len), pof $($tImg.Len)" }

# same flash device? jic tag 27 names it, pof tag 2
$jDev = $jp | Where-Object Tag -eq 27
$tDev = $tp | Where-Object Tag -eq 2
$jName = [Text.Encoding]::ASCII.GetString($jd, $jDev.Pos + 6, $jDev.Len).TrimEnd([char]0)
$tName = [Text.Encoding]::ASCII.GetString($td, $tDev.Pos + 6, $tDev.Len).TrimEnd([char]0)
if ($jName -ne $tName) { throw "Flash device differs: jic $jName, pof $tName" }

# 12-byte image header must agree, otherwise the layout is not understood
for ($i = 0; $i -lt 12; $i++) {
    if ($jd[$jImg.Pos + 6 + $i] -ne $td[$tImg.Pos + 6 + $i]) { throw "Flash image header differs" }
}

# the bitstream of the template (up to its last non-FF byte) must be the one in the .jic:
# otherwise the .sof belongs to another build, and tag 26 would describe another bitstream
$tStart = $tImg.Pos + 6 + 12
$jStart = $jImg.Pos + 6 + 12
$last = $tImg.Len - 12 - 1
while ($last -ge 0 -and $td[$tStart + $last] -eq 0xFF) { $last-- }
if ($last -lt 0) { throw "template holds no bitstream" }
for ($i = 0; $i -le $last; $i++) {
    if ($td[$tStart + $i] -ne $jd[$jStart + $i]) {
        throw ("Bitstream of {0} differs from the one in {1} at 0x{2:X6} - not the same build" -f $Sof, $Jic, $i)
    }
}

$od = [byte[]]$td.Clone()
[Array]::Copy($jd, $jImg.Pos + 6, $od, $tImg.Pos + 6, $jImg.Len)

# tag 26: stretch Page_0 over the whole flash. The Programmer writes only the range the
# page describes - with the bitstream length the game ROMs from 030000h stayed erased
# (error 8 without SD card, until 14.12.2026). Same number of hex digits, packet length
# unchanged.
$pPkt = $tp | Where-Object Tag -eq 26
$pText = [Text.Encoding]::ASCII.GetString($od, $pPkt.Pos + 6, $pPkt.Len)
$m = [regex]::Matches($pText, 'Page_0 [0-9A-F]{8} ([0-9A-F]{8});')
if ($m.Count -ne 1) { throw "tag 26: no single 'Page_0 <start> <length>' entry" }
$bits = ('{0:X8}' -f (($tImg.Len - 12) * 8))
$at = $pPkt.Pos + 6 + $m[0].Groups[1].Index
[Array]::Copy([Text.Encoding]::ASCII.GetBytes($bits), 0, $od, $at, 8)
$crc = Get-Crc16X25 $od ($tCrc.Pos + 6)
$od[$tCrc.Pos + 6] = [byte]($crc -band 0xFF)
$od[$tCrc.Pos + 7] = [byte]($crc -shr 8)

$outPath = [IO.Path]::GetFullPath([IO.Path]::Combine((Get-Location).Path, $Out))
[IO.File]::WriteAllBytes($outPath, $od)
Write-Host ("{0}: {1} bytes, device {2}, bitstream up to 0x{3:X6}, CRC {4:X4}" -f $outPath, $od.Length, $tName, $last, $crc)
