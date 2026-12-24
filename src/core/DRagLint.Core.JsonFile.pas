unit DRagLint.Core.JsonFile;

{ Writing a JSON file that a HUMAN maintains.

  WHY THIS UNIT EXISTS AT ALL
  ---------------------------
  drag-lint.json is hand-edited, lives in a git repository, and is read by other
  tools. Three properties therefore matter beyond "the keys are correct":

    * PRETTY-PRINTED. Minifying it destroys its readability and every future
      diff of it. Nothing gains from the smaller bytes.
    * NO BYTE-ORDER MARK. jq and strict JSON parsers choke on one;
      TFile.ReadAllText silently SKIPS it, so a tool that writes a BOM can never
      see its own damage.
    * ATOMIC. A plain write truncates the target before writing a byte, so an
      interruption leaves the file empty -- losing every section, not just the
      one being saved.

  Getting any of the three wrong fails silently. That is what happened: the
  correct implementation lived inside TManifestIO.Save, three copies in the IDE
  plugin's options pages did TFile.WriteAllText(Path, Root.ToJSON,
  TEncoding.UTF8) instead, and one of them carried a comment claiming it matched
  Save "byte-for-byte" -- the reverse of the truth. Pressing OK in Tools >
  Options collapsed a 313-line manifest to a single 5 KB line with a BOM on
  2026-08-27. No data was lost, which is exactly why nobody noticed.

  WHY src\core AND NOT src\index
  ------------------------------
  Two reasons, both learned the hard way in one battery run:

    * src\index is inside the extraction surface that
      DLT.T4fs1.ExtractorVersionGuard hashes, so a helper living there makes
      every future edit to it argue about DRAGLINT_EXTRACTOR_VERSION -- for code
      that cannot affect a parse.
    * the IDE plugin's design-time package compiles against src\delphi-plugin,
      src\lint and src\core only (DLTester DLT.V260ps2610a.LegacyCompiled, fixture T64).
      A plugin unit that reached into src\index simply did not build.

  So the shared helper belongs where both halves already look. }

interface

uses
  System.JSON;

/// <summary>Writes ARoot over APath: pretty-printed, UTF-8 with NO byte-order
/// mark, swapped into place with one atomic filesystem operation.</summary>
/// <param name="APath">The file to replace. It need not already exist.</param>
/// <param name="ARoot">The document to write. The CALLER keeps ownership and
/// must free it; nil is a no-op.</param>
/// <exception cref="EOSError">Raised when the atomic swap fails -- loudly, so a
/// caller cannot mistake a failed save for a successful one. The original file
/// is left completely untouched in that case.</exception>
/// <remarks>
/// Not thread-safe against concurrent writers of the same path; the
/// swap is atomic, so the loser simply overwrites rather than interleaving.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: [dclDragLintWizard,drag-lint]DRagLint.Core.ContextDefaults.MergeLibraryDefault (DRagLint.Core.ContextDefaults.pas), [drag-lint]DRagLint.Core.ContextDefaults.MigrateLegacyLibraryDefaults (DRagLint.Core.ContextDefaults.pas), [drag-lint]DRagLint.FieldRepo.BackupManifest.WriteManifest (DRagLint.FieldRepo.BackupManifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.Save (DRagLint.Index.Manifest.pas), [dclDragLintWizard,drag-lint]DRagLint.Index.Manifest.TManifestIO.SaveEdits (DRagLint.Index.Manifest.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.DeleteNamingPreset (DragLint.Plugin.LintOptionsFrame.pas), [dclDragLintWizard]DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.WriteNamingPreset (DragLint.Plugin.LintOptionsFrame.pas), [dclDragLintWizard]DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.WriteMaxReturnCases (DragLint.Plugin.OptionsFrames.pas),
/// [drag-lint]DRagLint.Project.ContextFile.SaveProjectContext (DRagLint.Project.ContextFile.pas)</para>
/// <para>Calls: MoveFileEx, PChar, System.JSON.TJSONAncestor.Format/1, System.SysUtils.RaiseLastOSError/0, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TEncoding.GetUTF8</para>
/// <para>Catches: Exception (re-raise)</para>
/// <para>Touches: file system</para>
/// <seealso cref="System.JSON.TJSONAncestor.Format"/>
/// <seealso cref="System.SysUtils.RaiseLastOSError"/>
/// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
/// <seealso cref="System.SysUtils.TEncoding.GetUTF8"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure WriteJsonFileAtomic(const APath: string; ARoot: TJSONObject);

/// <summary>A pretty-printed JSON document that every JSON parser reads (2.6 KNOWN26).</summary>
/// <param name="AValue">The object or array; the caller keeps ownership.</param>
/// <param name="AIndent">Spaces per level.</param>
/// <returns>TJSONAncestor.Format's text, except that a control character inside a string is written as a \uXXXX escape.</returns>
/// <remarks>Use it instead of Format for every document that leaves the program. RFC 8259 forbids a raw character below
/// U+0020 in a string; the RTL's Format and ToString escape only backspace, tab, line feed, form feed and carriage
/// return and write the others raw, so one literal such as #31 in the indexed source made the whole answer unreadable
/// for a strict parser. ToJSON is safe, but it is one line.</remarks>
function JsonDocText(const AValue: TJSONAncestor; AIndent: Integer = 2): string;  // dl:ok default-parameter@c527 -- REVIEWED 2026-12-24 SELFLZ26: two spaces is what every writer uses; the parameter exists for the rare other indent, an overload would be the same call

implementation

uses
  System.SysUtils
  , System.IOUtils
  , Winapi.Windows   { MoveFileEx / MOVEFILE_REPLACE_EXISTING -- the atomic swap }
  ;

function JsonDocText(const AValue: TJSONAncestor; AIndent: Integer): string;
const
  HEX_DIGITS = 4;
begin
  Result:= AValue.Format(AIndent);
  { The document's own line breaks are the only control characters Format writes outside a string. }
  var Raw: Integer:= 0;
  for var C: Char in Result do
    if (C < #32) and (C <> #13) and (C <> #10) then Inc(Raw);
  if Raw = 0 then Exit;
  var Text: TStringBuilder:= TStringBuilder.Create(Length(Result) + Raw * HEX_DIGITS);
  try
    for var C: Char in Result do
      if (C < #32) and (C <> #13) and (C <> #10) then Text.Append('\u').Append(IntToHex(Ord(C), HEX_DIGITS).ToLower)
      else Text.Append(C);
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

procedure WriteJsonFileAtomic(const APath: string; ARoot: TJSONObject);
var
  JsonText: string;
  TmpPath : string;
begin
  if ARoot = nil then Exit;

  { Format(2), NOT ToJSON -- see this unit's header for why the shape of the
    file is part of the contract rather than decoration. }
  JsonText:= JsonDocText(ARoot);

  { Atomic write. migrate-dbs calls this once per section moved -- up to 27
    times in one unattended run -- against the user's real, hand-maintained
    manifest. A plain TFile.WriteAllText TRUNCATES APath before writing a byte
    of the new content, so an interruption mid-write (a crash, a kill, a power
    loss) would leave drag-lint.json truncated or empty, losing every section's
    mapping and not just the one being saved right now. Write the full new
    content to a sibling temp file first (nothing yet depends on it), then swap
    it into place with ONE atomic filesystem operation: a MoveFileEx rename with
    MOVEFILE_REPLACE_EXISTING, which either fully succeeds or leaves the
    ORIGINAL file completely untouched -- there is no observable half-written
    state either way, whether or not APath already exists (the same call handles
    the very first save too).

    NOT TFile.Replace: its Delphi wrapper unconditionally runs its
    backup-filename parameter through TPath.GetFullPath, which raises
    EInOutArgumentException on an empty string -- there is no way to ask it for
    "no backup" even though the underlying Win32 ReplaceFile supports that
    directly (a NULL backup pointer), so the wrapper cannot be used without
    leaving a stray .bak file behind on every single save. MoveFileEx needs no
    backup at all. }

  { GetBytes, not WriteAllText(..., TEncoding.UTF8). TEncoding.UTF8 carries a
    PREAMBLE and WriteAllText emits it, so a hand-maintained drag-lint.json --
    which a real user edits, and which other, non-Delphi tooling (jq, a strict
    JSON parser) reads -- would open with EF BB BF at byte 0. TFile.ReadAllText
    silently skips a BOM on the way back in, which is exactly why this went
    unnoticed from inside drag-lint itself. GetBytes returns the same UTF-8
    WITHOUT the preamble: a manifest that needs a non-ASCII character (an
    accented path) still round-trips as UTF-8, while the ordinary all-ASCII
    manifest stays byte-for-byte plain ASCII, matching the file the user
    started with. }
  TmpPath:= APath + '.tmp';
  TFile.WriteAllBytes(TmpPath, TEncoding.UTF8.GetBytes(JsonText));
  try
    if not MoveFileEx(PChar(TmpPath), PChar(APath),
                      MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
      RaiseLastOSError;
  except
    if TFile.Exists(TmpPath) then TFile.Delete(TmpPath);  // dl:ok stat-gated-destructive@5d5d -- v167 LOOPZERO-DL: failure-path cleanup of OUR temp file before re-raise: a failed stat leaves a stray .tmp, it never deletes user data
    raise;
  end; // try
end;

end.
