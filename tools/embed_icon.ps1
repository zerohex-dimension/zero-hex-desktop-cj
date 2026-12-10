param(
  [Parameter(Mandatory = $true)][string]$Exe,
  [Parameter(Mandatory = $true)][string]$Ico
)
$ErrorActionPreference = "Stop"

Add-Type @"
using System;
using System.IO;
using System.Runtime.InteropServices;

public static class IconRes {
  [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
  static extern IntPtr BeginUpdateResource(string pFileName, bool bDeleteExistingResources);
  [DllImport("kernel32.dll", SetLastError = true)]
  static extern bool UpdateResource(IntPtr hUpdate, IntPtr lpType, IntPtr lpName, ushort wLanguage, byte[] lpData, uint cbData);
  [DllImport("kernel32.dll", SetLastError = true)]
  static extern bool EndUpdateResource(IntPtr hUpdate, bool fDiscard);

  public static string Apply(string exePath, string icoPath) {
    byte[] ico = File.ReadAllBytes(icoPath);
    if (ico.Length < 6 || ico[0] != 0 || ico[1] != 0 || ico[2] != 1 || ico[3] != 0) {
      return "bad ico header";
    }
    int count = BitConverter.ToUInt16(ico, 4);
    if (count <= 0) return "no images in ico";

    IntPtr h = BeginUpdateResource(exePath, false);
    if (h == IntPtr.Zero) return "BeginUpdateResource failed: " + Marshal.GetLastWin32Error();

    int[] bytesLen = new int[count];
    for (int i = 0; i < count; i++) {
      int e = 6 + 16 * i;
      int len = BitConverter.ToInt32(ico, e + 8);
      int off = BitConverter.ToInt32(ico, e + 12);
      byte[] img = new byte[len];
      Array.Copy(ico, off, img, 0, len);
      bytesLen[i] = len;
      if (!UpdateResource(h, (IntPtr)3, (IntPtr)(i + 1), 0, img, (uint)len)) {
        return "UpdateResource(icon " + (i + 1) + ") failed: " + Marshal.GetLastWin32Error();
      }
    }

    int groupLen = 6 + 14 * count;
    byte[] group = new byte[groupLen];
    group[0] = 0; group[1] = 0;
    group[2] = 1; group[3] = 0;
    group[4] = (byte)(count & 0xFF);
    group[5] = (byte)((count >> 8) & 0xFF);
    for (int i = 0; i < count; i++) {
      int src = 6 + 16 * i;
      int dst = 6 + 14 * i;
      group[dst + 0] = ico[src + 0];
      group[dst + 1] = ico[src + 1];
      group[dst + 2] = ico[src + 2];
      group[dst + 3] = ico[src + 3];
      group[dst + 4] = ico[src + 4];
      group[dst + 5] = ico[src + 5];
      group[dst + 6] = ico[src + 6];
      group[dst + 7] = ico[src + 7];
      Array.Copy(BitConverter.GetBytes(bytesLen[i]), 0, group, dst + 8, 4);
      Array.Copy(BitConverter.GetBytes((ushort)(i + 1)), 0, group, dst + 12, 2);
    }
    if (!UpdateResource(h, (IntPtr)14, (IntPtr)1, 0, group, (uint)groupLen)) {
      return "UpdateResource(group) failed: " + Marshal.GetLastWin32Error();
    }
    if (!EndUpdateResource(h, false)) {
      return "EndUpdateResource failed: " + Marshal.GetLastWin32Error();
    }
    return "ok";
  }
}
"@

$exePath = (Resolve-Path $Exe).Path
$icoPath = (Resolve-Path $Ico).Path
$result = [IconRes]::Apply($exePath, $icoPath)
Write-Output $result
if ($result -ne "ok") { exit 1 }
