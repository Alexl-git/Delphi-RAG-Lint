unit DRagLint.V151.TXT;

{ Wave v151 lane TXT -- raw-text rules on .pas and .dfm bytes (bidi and invisible characters, control characters, todo comments, file headers, hard-coded strings).
  Scaffold created EMPTY by lane FRAME; lane TXT owns this unit, its
  DRagLint.V151.TXT.Support helpers and DRagLint.Fix.V151.TXT. Called only by
  DRagLint.V151.Dispatch. How-to: C:\TEMP\claude\lanes\v151\FRAME\HOWTO-RULE-LANE.md. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

type
  /// <summary>Checker entry points of v151 lane TXT; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// Findings for ids not declared in Catalog are a lane bug: --rule would never reach them.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV151TXTRules = class
  public
    /// <summary>Declares every rule id this lane may emit: new ids (V151Rule) and host ids of in-place expansions (V151Host).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up (unit initialization of DRagLint.V151.Dispatch); must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V151.TXT.TV151TXTRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V151.TXT.TV151TXTRules.CheckFile"/>
    /// <seealso cref="DRagLint.V151.TXT.TV151TXTRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas (parse tree, index, library).</summary>
    /// <param name="ACtx">The file being linted; Store / LibStore may be nil.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.TXT.TV151TXTRules.Catalog"/>
    /// <seealso cref="DRagLint.V151.TXT.TV151TXTRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V151.TXT.TV151TXTRules.CheckProject"/>
    /// <seealso cref="DRagLint.V151.TXT.TV151TXTRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the .pas unit's sibling form file.</summary>
    /// <param name="ACtx">The file being linted; ACtx.DfmPath is not empty when this is called.</param>
    /// <returns>Findings (FilePath may be the .dfm); nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.TXT.TV151TXTRules.Catalog"/>
    /// <seealso cref="DRagLint.V151.TXT.TV151TXTRules.CheckFile"/>
    /// <seealso cref="DRagLint.V151.TXT.TV151TXTRules.CheckProject"/>
    /// <seealso cref="DRagLint.V151.TXT.TV151TXTRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the raw bytes of the .pas and of its sibling .dfm, before any decoding.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from (ACtx.Path or ACtx.DfmPath).</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: Copy, DRagLint.Core.Encoding.EnsureUtf8Bytes, DRagLint.Lint.Config.TLintConfig.StringOption, DRagLint.V151.Api.TV151FileCtx.Wants, DRagLint.V151.TXT.HasUtf16Bom, DRagLint.V151.TXT.Support.TxtCheckHeader, DRagLint.V151.TXT.Support.TxtIsBinaryDfm, DRagLint.V151.TXT.Support.TxtSanitizeUtf8, DRagLint.V151.TXT.Support.TxtScanChars, DRagLint.V151.TXT.Support.TxtScanText (+7 more)</para>
    /// <para>Returns: nil; Found.ToArray</para>
    /// <para>Complexity: 21 (cyclomatic, outer body), 39 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Encoding.EnsureUtf8Bytes"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.StringOption"/>
    /// <seealso cref="DRagLint.V151.Api.TV151FileCtx.Wants"/>
    /// <seealso cref="DRagLint.V151.TXT.HasUtf16Bom"/>
    /// <seealso cref="DRagLint.V151.TXT.Support.TxtCheckHeader"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check, lint-all only, run once after the per-file loop.</summary>
    /// <param name="ACtx">The project; Store is not nil.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.TXT.TV151TXTRules.Catalog"/>
    /// <seealso cref="DRagLint.V151.TXT.TV151TXTRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V151.TXT.TV151TXTRules.CheckFile"/>
    /// <seealso cref="DRagLint.V151.TXT.TV151TXTRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.Classes
  , System.IOUtils
  , DRagLint.Core.Encoding
  , DRagLint.Lint.Config { STROPT_HEADER }
  , DRagLint.V151.TXT.Support
  ;

const
  UTF8_BOM_LEN = 3; { EF BB BF }
  UTF8_BOM: array[0..2] of Byte = ($EF, $BB, $BF);
  UTF16LE_BOM: array[0..1] of Byte = ($FF, $FE);
  UTF16BE_BOM: array[0..1] of Byte = ($FE, $FF);

{ True when ABytes starts with a UTF-16 LE or BE byte order mark. }
function HasUtf16Bom(const ABytes: TBytes): Boolean;
begin
  Result:= (Length(ABytes) >= Length(UTF16LE_BOM))
    and (CompareMem(@ABytes[0], @UTF16LE_BOM[0], Length(UTF16LE_BOM)) or CompareMem(@ABytes[0], @UTF16BE_BOM[0], Length(UTF16BE_BOM)));
end;

class procedure TV151TXTRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule('bidi-control', 'security', 'warning',
    'Bidirectional control character in the source: the code can read differently from how it compiles'));
  ADecls.Add(V151Rule('invisible-char', 'security', 'warning',
    'Invisible or zero-width character in the source text'));
  ADecls.Add(V151Rule('control-char', 'bug-patterns', 'warning',
    'Control character or invalid UTF-8 byte in the source text'));
  ADecls.Add(V151Rule('todo-comment', 'other', 'hint',
    'Comment starts with an open-work marker (TODO, FIXME)', False));
  ADecls.Add(V151Rule('file-header', 'policy', 'hint',
    'File does not start with the configured header (lint config key header, else drag-lint-header.txt)', False));
  ADecls.Add(V151Rule('hardcoded-string', 'other', 'hint',
    'String literal with text for people in a statement: use a resourcestring', False));
end;

class function TV151TXTRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@b0e1 -- REVIEWED 2026-11-14 v151 INT: fixed TV151 frame hook signature; this lane has no rule on that hook
begin
  Result:= nil;
end;

class function TV151TXTRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@353b -- REVIEWED 2026-11-14 v151 INT: fixed TV151 frame hook signature; this lane has no rule on that hook
begin
  Result:= nil;
end;

class function TV151TXTRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;
var
  Found: TList<TLintFinding>;
  Wants: TTXTCharWants;
  Utf8: TBytes;
  HadBom, IsPas: Boolean;
  Src: string;
begin
  Result:= nil;
  if (Length(ABytes) = 0) or TxtIsBinaryDfm(ABytes) then Exit;
  IsPas:= SameText(ExtractFileExt(AFilePath), '.pas');
  Wants.Control:= ACtx.Wants('control-char');
  Wants.Bidi   := ACtx.Wants('bidi-control');
  Wants.Invis  := ACtx.Wants('invisible-char');
  Found:= TList<TLintFinding>.Create;
  try
    HadBom:= (Length(ABytes) >= 3) and (ABytes[0] = $EF) and (ABytes[1] = $BB) and (ABytes[2] = $BF);  // dl:ok magic-literal@8821 -- REVIEWED 2026-11-14 v151 INT: a spec value / fixed offset or length read at its single use site; a named constant adds nothing
    { v152 VOPEN: a UTF-8 BOM file is scanned on its RAW bytes after the BOM. EnsureUtf8Bytes
      re-reads a BOM file with an invalid byte as CP1252 (B07), which turns that byte into a
      valid character and hid the invalid-UTF-8 control-char finding. }
    Utf8:= if HadBom then Copy(ABytes, UTF8_BOM_LEN, MaxInt) else EnsureUtf8Bytes(ABytes);
    { 1.68 SCAGAPS: a UTF-16 LE / BE file is decoded WITH its byte order mark (TEncoding.GetString keeps it), so
      the mark came back as U+FEFF at 1:1 and was reported as invisible-char. It is the encoding, not text: drop it. }
    if (not HadBom) and HasUtf16Bom(ABytes) and (Length(Utf8) >= UTF8_BOM_LEN) and CompareMem(@Utf8[0], @UTF8_BOM[0], UTF8_BOM_LEN) then
      Utf8:= Copy(Utf8, UTF8_BOM_LEN, MaxInt);
    if Wants.Control or Wants.Bidi or Wants.Invis then
      TxtScanChars(Utf8, HadBom, AFilePath, Wants, Found);
    if IsPas and (ACtx.Wants('todo-comment') or ACtx.Wants('hardcoded-string') or ACtx.Wants('file-header')) then
    begin
      Src:= TEncoding.UTF8.GetString(TxtSanitizeUtf8(Utf8));
      if ACtx.Wants('todo-comment') or ACtx.Wants('hardcoded-string') then
        TxtScanText(Src, AFilePath, ACtx.Wants('todo-comment'), ACtx.Wants('hardcoded-string'), Found,
          ACtx.Cfg.RuleParam('hardcoded-string', 'message-exceptions', ''));  { 2.3 owner ruling HARDSTR23 }
      if ACtx.Wants('file-header') then
        TxtCheckHeader(Src, AFilePath, ACtx.Cfg.StringOption(STROPT_HEADER, ''), ACtx.Cfg.ConfigDir, Found);
    end;
    Result:= Found.ToArray;
  finally
    Found.Free;
  end;
end;

class function TV151TXTRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@7dc0 -- REVIEWED 2026-11-14 v151 INT: fixed TV151 frame hook signature; this lane has no rule on that hook
begin
  Result:= nil;
end;

end.
