third_party\webview2 -- the WebView2 loader drag-lint-view.exe needs beside it (spec 3.3 rule 3:
never from PATH; Studio 37 does not ship it).

x64\WebView2Loader.dll  from the NuGet package Microsoft.Web.WebView2 1.0.2903.40,
  runtimes\win-x64\native\WebView2Loader.dll, 165968 bytes,
  SHA-256 462B36FD1BE6CA9F7563466A89E57C41EF4A4DEF3E0A84FA885D203AEA4A3AAF.
License: installer\licenses\WebView2-LICENSE.txt (BSD-style, redistribution allowed with the notice).
Staged by build\stage-engine.ps1 into the engine folder; shipped by installer\drag-lint.iss.

MicrosoftEdgeWebview2Setup.exe  Microsoft's Evergreen Bootstrapper, version 1.3.331.7, 1997576 bytes,
  SHA-256 63E5BF691A7EF836950A28AB98DCA63A0572BDADABE15A69588E61CF7F1812A1, Authenticode "Microsoft
  Corporation" (valid), taken 2026-12-24 from https://go.microsoft.com/fwlink/p/?LinkId=2124703.
  Packaging it with an app is one of the two documented ways to deploy the Runtime:
  https://learn.microsoft.com/en-us/microsoft-edge/webview2/concepts/distribution
  ("download the bootstrapper and package it with your WebView2 app"). Shipped by installer\drag-lint.iss,
  run only when no Runtime is present; Build-Installer.ps1 refuses it unless the signature is Microsoft's.
