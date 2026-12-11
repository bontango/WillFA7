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

  The script takes the ROM-free release .pof as template, swaps its flash image for the
  one from the .jic (byte for byte the image that was tested on the board) and fixes the
  CRC. Result: an Active Serial .pof whose flash contents equal the .jic exactly.

  The output contains copyrighted game ROMs: name it *_roms.pof (git-ignored).

.EXAMPLE
  scripts\jic_to_pof.ps1 -Jic bin\Cyclone_II\willfa7_v131_roms.jic `
                         -Template bin\Cyclone_II\WillFA7_v131.pof `
                         -Out bin\Cyclone_II\willfa7_v131_roms.pof
#>
param(
    [Parameter(Mandatory)] [string] $Jic,
    [Parameter(Mandatory)] [string] $Template,
    [Parameter(Mandatory)] [string] $Out
)
$ErrorActionPreference = 'Stop'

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

$jd = [IO.File]::ReadAllBytes((Resolve-Path $Jic))
$td = [IO.File]::ReadAllBytes((Resolve-Path $Template))
if ([Text.Encoding]::ASCII.GetString($jd, 0, 3) -ne 'JIC') { throw "$Jic is not a .jic" }
if ([Text.Encoding]::ASCII.GetString($td, 0, 3) -ne 'POF') { throw "$Template is not a .pof" }

$jp = Read-Packets $jd
$tp = Read-Packets $td
[void](Test-Crc $jd $jp $Jic)          # both inputs must be intact
$tCrc = Test-Crc $td $tp $Template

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

$od = [byte[]]$td.Clone()
[Array]::Copy($jd, $jImg.Pos + 6, $od, $tImg.Pos + 6, $jImg.Len)
$crc = Get-Crc16X25 $od ($tCrc.Pos + 6)
$od[$tCrc.Pos + 6] = [byte]($crc -band 0xFF)
$od[$tCrc.Pos + 7] = [byte]($crc -shr 8)

$outPath = [IO.Path]::GetFullPath([IO.Path]::Combine((Get-Location).Path, $Out))
[IO.File]::WriteAllBytes($outPath, $od)
Write-Host ("{0}: {1} bytes, device {2}, CRC {3:X4}" -f $outPath, $od.Length, $tName, $crc)
