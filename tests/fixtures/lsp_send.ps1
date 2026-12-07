# lsp_send.ps1 -- generate Content-Length framed LSP message sequences (replaces lsp_send.py; no python).
#
# Usage: pwsh -NoProfile -File lsp_send.ps1 <TEST_ID> <output_file>
#
# Writes binary LSP frames to <output_file>, ready to pipe into drag-lint.exe lsp.
# Document URIs are built from THIS script's folder, not hard-coded: the index (t8.sqlite) stores the
# paths of wherever the repo is checked out, and a hover or completion on a URI the index does not
# hold answers null (backlog L#30). Exit 1 on an unknown test id.
param(
  [Parameter(Mandatory)][string]$TestId,
  [Parameter(Mandatory)][string]$OutFile
)
$ErrorActionPreference = 'Stop'
function Get-FileUri([string]$Name) { ([Uri]([IO.Path]::GetFullPath((Join-Path $PSScriptRoot $Name)))).AbsoluteUri }
$init = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"capabilities":{}}}'
switch ($TestId) {
  # Hover on "GetBaz" in Docs.pas line 14 (0-based 13), col 15 (0-based): the doc-enriched markdown
  # carries its summary and its `value` param.
  'T12' { $msgs = @($init,
      ('{"jsonrpc":"2.0","id":2,"method":"textDocument/hover","params":{"textDocument":{"uri":"' + (Get-FileUri 'Docs.pas') + '"},"position":{"line":13,"character":15}}}'),
      '{"jsonrpc":"2.0","method":"exit"}') }
  # Completion inside "GetBaz" on line 14 (0-based 13), col 15: prefix "GetBa" -> FindSymbolsByPrefix
  # should include GetBaz.
  'T24' { $msgs = @($init,
      ('{"jsonrpc":"2.0","id":2,"method":"textDocument/completion","params":{"textDocument":{"uri":"' + (Get-FileUri 'Docs.pas') + '"},"position":{"line":13,"character":15}}}'),
      '{"jsonrpc":"2.0","id":3,"method":"shutdown","params":{}}') }
  # SignatureHelp: Calls.pas line 16 (0-based 15) = "  Compute(10);", character 9 = just after '('.
  'T25' { $msgs = @($init,
      ('{"jsonrpc":"2.0","id":2,"method":"textDocument/signatureHelp","params":{"textDocument":{"uri":"' + (Get-FileUri 'Calls.pas') + '"},"position":{"line":15,"character":9}}}'),
      '{"jsonrpc":"2.0","id":3,"method":"shutdown","params":{}}') }
  # didOpen on LoopFBN.pas, which has FieldByName-in-loop findings.
  'T26' { $msgs = @($init,
      ('{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"' + (Get-FileUri 'LoopFBN.pas') + '","languageId":"pascal","version":1,"text":""}}}'),
      '{"jsonrpc":"2.0","id":2,"method":"shutdown","params":{}}') }
  default { [Console]::Error.WriteLine("Unknown test id: $TestId"); exit 1 }
}
$ms = New-Object IO.MemoryStream
foreach ($m in $msgs) {
  $b = [Text.Encoding]::UTF8.GetBytes($m)
  $h = [Text.Encoding]::UTF8.GetBytes("Content-Length: $($b.Length)`r`n`r`n")
  $ms.Write($h, 0, $h.Length); $ms.Write($b, 0, $b.Length)
}
[IO.File]::WriteAllBytes($OutFile, $ms.ToArray())
