[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
throw @'
STOP: This legacy P4.34 collector used a PC Frida listen connection, but the
installed P4.33 ARM64 lineage preserves Gadget config SHA256
130ab9bb72ab62fe821625880ffe2de891da878ccf2aefefe53f9396a2070005,
which is autonomous SCRIPT mode:
{"interaction":{"type":"script","path":"libsaomd_boot.js.so","on_change":"ignore"}}

A listen-mode device.get_process("Gadget") connection is therefore not a valid
diagnostic path for the installed P4.33 build and can repeatedly end with
frida.TransportError: connection closed.

Use the guarded autonomous path instead:
  1. Prepare-SAOMD-P4.34-Quest-Autoprobe.ps1
  2. Install-SAOMD-P4.34-Quest-Autoprobe.ps1 -ReviewOnly
  3. Install-SAOMD-P4.34-Quest-Autoprobe.ps1 -Apply
  4. Collect-SAOMD-P4.34-Quest-Autoprobe.ps1

The replacement collector uses Android logcat only and requires no PC Frida
listener.
'@
