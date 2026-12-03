<#
  PascalCodeOnly.ps1 -- dot-source; defines ConvertTo-PascalCodeOnly.

  v165 EXT-PIN X16 (2026-12-03): the extractor and resolver version guards hash Object Pascal
  source. A COMMENT-ONLY edit (a dl:ok review marker re-stamped, a /// doc line, a { note })
  cannot change what the indexer extracts or the resolver binds, yet it moved the hash and
  forced a hash-only re-pin (1.63 had four of them). The guards now hash the CODE of a span:

    * // line comments, { } comments and (* *) comments are dropped;
    * a compiler directive ({$...} or (*$...*)) is KEPT verbatim -- it decides which branches
      are parsed, so it is code here;
    * a string literal ('...', with '' as the embedded quote) is KEPT verbatim, so '//' or '{'
      inside a string is never taken for a comment;
    * every run of whitespace and comments collapses to ONE space, so a comment that separated
      two tokens still separates them and a re-indented / re-wrapped line hashes the same.

  Anything else -- an identifier, a keyword, an operator, a literal -- changes the hash.
#>
$script:PascalCodeOnlyRx = [regex]::new(
  "('[^'\r\n]*')" +                                       # 1: string literal (kept)
  "|(\{\$[^}]*\}|\(\*\$[\s\S]*?\*\))" +                   # 2: compiler directive (kept)
  "|((?:\s|//[^\r\n]*|\{(?!\$)[^}]*\}|\(\*(?!\$)[\s\S]*?\*\))+)",   # 3: whitespace / comments -> one space
  [System.Text.RegularExpressions.RegexOptions]::Compiled)

function ConvertTo-PascalCodeOnly([string]$Text) {
  if ([string]::IsNullOrEmpty($Text)) { return '' }
  $out = $script:PascalCodeOnlyRx.Replace($Text, {
      param($m)
      if ($m.Groups[3].Success) { ' ' } else { $m.Value }
    })
  return $out.Trim()
}
