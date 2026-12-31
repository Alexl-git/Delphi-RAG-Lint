unit DRagLint.Lint.ProjectChecks.Parse;

// v0.65: pure (DB-free, FireDAC-free) parsing & normalization helpers for the
// project-membership lint rules (unit-not-in-dpr / used-unit-not-resolvable).
// Split out of DRagLint.Lint.ProjectChecks so they can be unit-tested with a
// trivial standalone dcc64 build (no SQLite/FireDAC/Core deps). The split also
// isolates the brittle text-parsing from the DB-touching rule logic.

interface

uses
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.RegularExpressions
  , System.Generics.Collections
  ;

type
  /// <summary>How a used unit was resolved (or urvNone when unresolvable).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.ProjectChecks.Parse.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUnitResolveVia = (urvNone, urvProjectMember, urvLibrary, urvAlias, urvRtlNamespace);
  /// <summary>Result of ResolveUsedUnit: whether the unit resolves, and via which source.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Lint.ProjectChecks.Parse.pas), DRagLint.Lint.ProjectChecks.Parse.ResolveUsedUnit (DRagLint.Lint.ProjectChecks.Parse.pas)</para>
  /// <para>Used in units: DRagLint.Lint.ProjectChecks.Parse</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUnitResolution = record
    Resolvable: Boolean;
    Via       : TUnitResolveVia;
  end;

/// <summary>Normalize a unit name or file path to a bare lower-case unit-name
/// segment, used on BOTH sides of every membership comparison so they match.</summary>
/// <param name="AName"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto type -->string</returns>
/// <remarks>
/// Only a known SOURCE extension (.pas/.dpk/.dpr) is stripped; a dotted
/// namespace like 'Foo.ViewModel' must NOT lose '.ViewModel' to ChangeFileExt
/// (FP-9). 'Foo.ViewModel' and 'Foo.ViewModel.pas' both -> 'viewmodel';
/// 'System.SysUtils' -> 'sysutils' (matches the index's last-segment norm).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectChecks.Parse.ResolveUsedUnit (DRagLint.Lint.ProjectChecks.Parse.pas), DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUnitsInDpr (DRagLint.Lint.ProjectChecks.pas), DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUsedUnitResolvable (DRagLint.Lint.ProjectChecks.pas)</para>
/// <para>Calls: Copy, System.SysUtils.ChangeFileExt, System.SysUtils.ExtractFileExt, System.SysUtils.ExtractFileName, System.SysUtils.LastDelimiter, System.SysUtils.LowerCase/1</para>
/// <para>Pure</para>
/// <seealso cref="System.SysUtils.ChangeFileExt"/>
/// <seealso cref="System.SysUtils.ExtractFileExt"/>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <seealso cref="System.SysUtils.LastDelimiter"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NormUnit(const AName: string): string;

/// <summary>Normalise a unit name or path for comparison, KEEPING the dotted
/// qualification: strips any directory and .pas/.dpk/.dpr extension and
/// lowercases, so 'Foo.ViewModel' and 'src\Foo.ViewModel.pas' compare equal --
/// but 'A.Drift' and 'B.Drift' stay DISTINCT.</summary>
/// <param name="AName">A unit name or a path to its source file.</param>
/// <returns>The lowercased, extension-free, still-qualified unit name.</returns>
/// <remarks>
/// <para>Use this, not <see cref="NormUnit"/>, whenever BOTH sides of the
/// comparison carry their full qualification -- as they do when a .dproj's
/// DCCReference list is matched against its .dpr's uses clause. NormUnit
/// additionally truncates to the LAST dot-segment, which collapses
/// <c>DRagLint.Doc.Drift</c> and <c>DRagLint.Index.Drift</c> onto the same key
/// <c>drift</c>, so a unit listed in the .dproj but missing from the .dpr was
/// silently satisfied by an unrelated namesake.</para>
/// <para>NormUnit's truncation is still correct where it is used to match a
/// LEGACY UNQUALIFIED name against a qualified file -- <c>Graphics</c> against
/// <c>Vcl.Graphics.pas</c> -- which is the FP-9 class it was added for. That is
/// why the truncation is not simply removed.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUnitsInDpr (DRagLint.Lint.ProjectChecks.pas)</para>
/// <para>Calls: System.SysUtils.ChangeFileExt, System.SysUtils.ExtractFileExt, System.SysUtils.ExtractFileName, System.SysUtils.LowerCase/1</para>
/// <para>Pure</para>
/// <seealso cref="System.SysUtils.ChangeFileExt"/>
/// <seealso cref="System.SysUtils.ExtractFileExt"/>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NormUnitQualified(const AName: string): string;

/// <summary>Blank out Pascal comments -- { ... }, (* ... *), and // ... -- in
/// place, preserving overall length and every line-break so byte offsets and
/// line numbers stay valid. String literals ('...') are left intact.</summary>
/// <param name="ASrc"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: ASrc.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Doc.Drift.ReadDeclLine (DRagLint.Doc.Drift.pas), DRagLint.Doc.ExampleCheck.IsWholeFile (DRagLint.Doc.ExampleCheck.pas), DRagLint.Doc.ExampleCheck.WriteExample (DRagLint.Doc.ExampleCheck.pas), DRagLint.Doc.Facts.ReadDeclLine (DRagLint.Doc.Facts.pas), DRagLint.FormsMap.ReadPasLinesScrubbed (DRagLint.FormsMap.pas) (+15 more)</para>
/// <para>Calls: DRagLint.Core.TextBlocks.HideTextBlocks, DRagLint.Lint.ProjectChecks.Parse.StripPasCommentsKeepLayout.Blank</para>
/// <para>Complexity: 23 (cyclomatic, outer body), 63 lines (full implementation)</para>
/// <seealso cref="DRagLint.Core.TextBlocks.HideTextBlocks"/>
/// <seealso cref="DRagLint.Lint.ProjectChecks.Parse.StripPasCommentsKeepLayout.Blank"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function StripPasCommentsKeepLayout(const ASrc: string): string;

/// <summary>Extract unit names from the uses/contains/requires clauses in the
/// given .dpr/.dpk source text. Form-name hints and compiler directives are
/// scrubbed first so they are never mis-read as units (FP-8).</summary>
/// <param name="AContent"><!-- drag-lint:auto type -->const string</param>
/// <param name="AUsesStartLine">Receives the 1-based line of the first clause.</param>
/// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: List.ToArray.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.VerifyEdit.DirectUsers (DRagLint.CLI.VerifyEdit.pas), DRagLint.Lint.ProjectChecks.Parse.ExtractUsesNames (DRagLint.Lint.ProjectChecks.Parse.pas)</para>
/// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Create, DRagLint.Core.DelphiName.TNameRegEx.Match/1, DRagLint.Lint.ProjectChecks.Parse.StripPasCommentsKeepLayout, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.SameText/2</para>
/// <para>Mutates: AUsesStartLine (out)</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Create"/>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Match"/>
/// <seealso cref="DRagLint.Lint.ProjectChecks.Parse.StripPasCommentsKeepLayout"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseUsesFromContent(const AContent: string; out AUsesStartLine: Integer): TArray<string>;

/// <summary>Read a .dpr/.dpk file and extract its uses-clause unit names.</summary>
/// <param name="AProgramPath"><!-- drag-lint:auto type -->const string</param>
/// <param name="AUsesStartLine"><!-- drag-lint:auto type -->out Integer</param>
/// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed:
/// ParseUsesFromContent(TFile.ReadAllText(AProgramPath), AUsesStartLine).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUnitsInDpr (DRagLint.Lint.ProjectChecks.pas)</para>
/// <para>Calls: DRagLint.Core.Encoding.TSourceFile.ReadAllText/1, DRagLint.Lint.ProjectChecks.Parse.ParseUsesFromContent</para>
/// <para>Mutates: AUsesStartLine (out)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
/// <seealso cref="DRagLint.Lint.ProjectChecks.Parse.ParseUsesFromContent"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ExtractUsesNames(const AProgramPath: string; out AUsesStartLine: Integer): TArray<string>;

/// <summary>The units that a .dpr / .dpk lists with the path of their file: `Name in 'Name.pas'`.</summary>
/// <param name="AProgramPath">The .dpr / .dpk; a missing file gives an empty list.</param>
/// <returns>The unit names in the order of the file.</returns>
/// <remarks>The IDE writes a DCCReference into the .dproj for these units only. A unit named without a path is found by the search path.</remarks>
/// <exception cref="ESourceUnreadable">The file is there but cannot be read.</exception>
function UnitsWithPath(const AProgramPath: string): TArray<string>;

/// <summary>Read the .pas/.dpk &lt;DCCReference Include="..."/&gt; entries from a .dproj.</summary>
/// <param name="ADprojPath"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: List.ToArray.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoParamArray.CollectUnits (DRagLint.CLI.RepoParamArray.pas), DRagLint.CLI.VerifyEdit.ProjectUnits (DRagLint.CLI.VerifyEdit.pas), DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUnitsInDpr (DRagLint.Lint.ProjectChecks.pas), DRagLint.Lint.SharedScope.NoteUnindexedPeer (DRagLint.Lint.SharedScope.pas), DRagLint.Lint.SharedScope.UnitsListedBy (DRagLint.Lint.SharedScope.pas)</para>
/// <para>Calls: DRagLint.Core.DelphiName.TNameRegEx.Create, DRagLint.Core.DelphiName.TNameRegEx.Match/1, DRagLint.Core.Encoding.TSourceFile.ReadAllText/1, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.ExtractFileExt, System.SysUtils.SameText/2</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Create"/>
/// <seealso cref="DRagLint.Core.DelphiName.TNameRegEx.Match"/>
/// <seealso cref="DRagLint.Core.Encoding.TSourceFile.ReadAllText"/>
/// <seealso cref="System.Generics.Collections.TList.Add"/>
/// <seealso cref="System.Generics.Collections.TList.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReadDCCReferences(const ADprojPath: string): TArray<string>;

/// <summary>Find the sibling .dpr or .dpk for a .dproj, or '' if none exists.</summary>
/// <param name="ADprojPath"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->string -- Observed: ''.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectChecks.TProjectChecks.CheckNonUsesLinks (DRagLint.Lint.ProjectChecks.pas), DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUnitsInDpr (DRagLint.Lint.ProjectChecks.pas), DRagLint.Lint.SharedScope.NoteUnindexedPeer (DRagLint.Lint.SharedScope.pas), DRagLint.Lint.SharedScope.UnitsListedBy (DRagLint.Lint.SharedScope.pas)</para>
/// <para>Calls: System.SysUtils.ChangeFileExt, System.SysUtils.ExtractFileName, System.SysUtils.ExtractFilePath</para>
/// <para>Touches: file system</para>
/// <seealso cref="System.SysUtils.ChangeFileExt"/>
/// <seealso cref="System.SysUtils.ExtractFileName"/>
/// <seealso cref="System.SysUtils.ExtractFilePath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindSiblingProgramFile(const ADprojPath: string): string;

/// <summary>True if AUnitName is a classic Delphi unit alias (WinTypes, WinProcs,
/// DbiTypes, DbiProcs, DbiErrs) -- the compiler maps these to a real unit, so a
/// `uses` of one is always resolvable.</summary>
/// <param name="AUnitName"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->Boolean -- Observed: False.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Index.ListedUnits.MissingListedUnits (DRagLint.Index.ListedUnits.pas), DRagLint.Lint.ProjectChecks.Parse.ResolveUsedUnit (DRagLint.Lint.ProjectChecks.Parse.pas)</para>
/// <para>Calls: System.SysUtils.LowerCase/1, System.SysUtils.Trim</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsStandardUnitAlias(const AUnitName: string): Boolean;

/// <summary>True if AUnitName is an RTL/framework unit by namespace (System.*,
/// Vcl.*, Fmx.*, Winapi.*, Data.*, Datasnap.*, Soap.*, Web.*, FireDAC.*) or a
/// classic bare RTL name (Forms, SysUtils, Classes, Windows, ...). Belt-and-
/// suspenders so incomplete library-index coverage never false-flags core RTL.</summary>
/// <param name="AUnitName"><!-- drag-lint:auto type -->const string</param>
/// <returns><!-- drag-lint:auto -->Boolean -- Observed: False;
/// IsUnscopedRtlUnit(LowName).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Index.ListedUnits.MissingListedUnits (DRagLint.Index.ListedUnits.pas), DRagLint.Lint.ProjectChecks.Parse.ResolveUsedUnit (DRagLint.Lint.ProjectChecks.Parse.pas)</para>
/// <para>Calls: DRagLint.Lint.ProjectChecks.Parse.IsUnscopedRtlUnit, System.StrUtils.StartsText, System.SysUtils.LowerCase/1, System.SysUtils.Trim</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Lint.ProjectChecks.Parse.IsUnscopedRtlUnit"/>
/// <seealso cref="System.StrUtils.StartsText"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsRtlNamespaceUnit(const AUnitName: string): Boolean;

/// <summary>Decide whether a used unit resolves to something known. Order:
/// project member -> platform library -> standard alias -> RTL namespace.
/// The two predicates receive the NORMALIZED name (NormUnit).</summary>
/// <param name="AUnitName">Verbatim used unit name, e.g. 'Bde.DBTables'.</param>
/// <param name="AIsProjectMember">Given a normalized stem, is it an indexed project unit?</param>
/// <param name="AIsInLibrary">Given a normalized stem, is it in the platform library DB?</param>
/// <returns><!-- drag-lint:auto type -->TUnitResolution</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Lint.ProjectChecks.TProjectChecks.CheckUsedUnitResolvable (DRagLint.Lint.ProjectChecks.pas)</para>
/// <para>Calls: AIsInLibrary, AIsProjectMember, DRagLint.Lint.ProjectChecks.Parse.IsRtlNamespaceUnit, DRagLint.Lint.ProjectChecks.Parse.IsStandardUnitAlias, DRagLint.Lint.ProjectChecks.Parse.NormUnit</para>
/// <para>Pure</para>
/// <seealso cref="DRagLint.Lint.ProjectChecks.Parse.IsRtlNamespaceUnit"/>
/// <seealso cref="DRagLint.Lint.ProjectChecks.Parse.IsStandardUnitAlias"/>
/// <seealso cref="DRagLint.Lint.ProjectChecks.Parse.NormUnit"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolveUsedUnit(const AUnitName: string;
  const AIsProjectMember, AIsInLibrary: TFunc<string, Boolean>): TUnitResolution;

implementation

uses
  DRagLint.Core.NameRegEx,
  System.StrUtils,
  DRagLint.Core.Encoding, { TSourceFile }
  DRagLint.Core.TextBlocks;

function NormUnit(const AName: string): string;
const
  CSrcExt: array[0..2] of string = ('.pas', '.dpk', '.dpr');
var
  Ext   : string ;
  DotPos: Integer;
  I     : Integer;
begin
  Result:= ExtractFileName(AName);
  Ext   := LowerCase(ExtractFileExt(Result));
  for I:= Low(CSrcExt) to High(CSrcExt) do
    if Ext = CSrcExt[I] then
    begin
      Result:= ChangeFileExt(Result, '');
      Break;
    end;
  Result:= LowerCase(Result);
  DotPos:= LastDelimiter('.', Result);
  if DotPos > 0 then Result:= Copy(Result, DotPos + 1, MaxInt);
end;

function NormUnitQualified(const AName: string): string;
const
  CSrcExt: array[0..2] of string = ('.pas', '.dpk', '.dpr');
var
  Ext: string ;
  I  : Integer;
begin
  { Identical to NormUnit except for the last-dot-segment truncation: directory
    and a KNOWN SOURCE extension are stripped, the rest is lowercased, and the
    namespace qualification is kept. ChangeFileExt alone would eat '.ViewModel'
    from 'Foo.ViewModel', which is the FP-9 trap, hence the extension whitelist. }
  Result:= ExtractFileName(AName);
  Ext   := LowerCase(ExtractFileExt(Result));
  for I:= Low(CSrcExt) to High(CSrcExt) do
    if Ext = CSrcExt[I] then
    begin
      Result:= ChangeFileExt(Result, '');
      Break;
    end;
  Result:= LowerCase(Result);
end;

function StripPasCommentsKeepLayout(const ASrc: string): string;
var
  I, N    : Integer;
  InString: Boolean;

  procedure Blank(AIdx: Integer);
  begin
    if (Result[AIdx] <> #10) and (Result[AIdx] <> #13) then Result[AIdx]:= ' ';
  end;

begin
  var Src: string:= HideTextBlocks(ASrc);
  Result:= Src;
  N:= Length(ASrc);
  InString:= False;
  I:= 1;
  while I <= N do
  begin
    if InString then
    begin
      if Src[I] = '''' then InString:= False;
      Inc(I);
      Continue;
    end;
    case Src[I] of
      '''':
        begin
          InString:= True;
          Inc(I);
        end;
      '{':
        begin
          while (I <= N) and (Src[I] <> '}') do begin Blank(I);
          Inc(I); end;
          if I <= N then begin Blank(I);
          Inc(I); end;
        end;
      '(':
        if (I < N) and (Src[I + 1] = '*') then
        begin
          Blank(I);
          Blank(I + 1);
          Inc(I, 2);
          while (I < N) and not ((Src[I] = '*') and (Src[I + 1] = ')')) do begin Blank(I);
          Inc(I); end;
          if I < N then begin Blank(I);
          Blank(I + 1);
          Inc(I, 2); end
          else if I = N then begin Blank(I);
          Inc(I); end;
        end
        else
          Inc(I);
      '/':
        if (I < N) and (Src[I + 1] = '/') then
          while (I <= N) and (Src[I] <> #10) and (Src[I] <> #13) do begin Blank(I);
          Inc(I); end
        else
          Inc(I);
    else
      Inc(I);
    end;
  end;
end; // function

function ParseUsesFromContent(const AContent: string; out AUsesStartLine: Integer): TArray<string>;
var
  Scrubbed : string       ;
  RE       : TRegEx       ;
  UnitRE   : TRegEx       ;
  M        : TMatch       ;
  U        : TMatch       ;
  Clause   : string       ;
  List     : TList<string>;
  Idx      : Integer      ;
  LineCount: Integer      ;
  Pos      : Integer      ;
begin
  AUsesStartLine:= 1;
  // FP-8: scrub comments so form hints ({frmMain}) and directives ({$IFDEF})
  // inside the clause are not mis-extracted as units, and so a stray ';' inside
  // a hint cannot truncate the clause match.
  Scrubbed:= StripPasCommentsKeepLayout(AContent);
  // Match `uses ... ;`, `contains ... ;`, `requires ... ;`.
  RE:= TRegEx.Create('\b(uses|contains|requires)\b\s*(.*?);', [roIgnoreCase, roSingleLine]);
  // Inside the clause, a unit reference looks like `Name` or `Name in ''...''`.
  UnitRE:= TRegEx.Create('([A-Za-z_][A-Za-z0-9_\.]*)\s*(?:in\s+''[^'']*'')?', [roIgnoreCase]);
  List:= TList<string>.Create;
  try
    M:= RE.Match(Scrubbed);
    while M.Success do
    begin
      Clause:= M.Groups[2].Value;
      // Track the line of the first uses clause for the finding's location.
      if List.Count = 0 then
      begin
        LineCount:= 1;
        Pos:= M.Index;
        for Idx:= 1 to Pos do
          if (Idx <= Length(Scrubbed)) and (Scrubbed[Idx] = #10) then Inc(LineCount);
        AUsesStartLine:= LineCount;
      end;
      U:= UnitRE.Match(Clause);
      while U.Success do
      begin
        if (U.Groups[1].Value <> '') and (not SameText(U.Groups[1].Value, 'in')) then List.Add(U.Groups[1].Value);
        U:= U.NextMatch;
      end;
      M:= M.NextMatch;
    end; // while
    Result:= List.ToArray;
  finally
    List.Free;
  end; // try
end; // function

function ExtractUsesNames(const AProgramPath: string; out AUsesStartLine: Integer): TArray<string>;
begin
  AUsesStartLine:= 1;
  if not TFile.Exists(AProgramPath) then Exit(nil);
  Result:= ParseUsesFromContent(TSourceFile.ReadAllText(AProgramPath), AUsesStartLine);
end;

function UnitsWithPath(const AProgramPath: string): TArray<string>;
begin
  Result:= nil;
  if not TFile.Exists(AProgramPath) then Exit;
  var Text: string:= StripPasCommentsKeepLayout(TSourceFile.ReadAllText(AProgramPath));
  var WithPath: TRegEx:= TRegEx.Create('([A-Za-z_][\w\.]*)\s+in\s+''', [roIgnoreCase]);
  for var Clause: TMatch in TRegEx.Matches(Text, '\b(?:uses|contains|requires)\b\s*(.*?);', [roIgnoreCase, roSingleLine]) do
    for var Item: TMatch in WithPath.Matches(Clause.Groups[1].Value) do
      Result:= Result + [Item.Groups[1].Value];
end;

function ReadDCCReferences(const ADprojPath: string): TArray<string>;
var
  Content: string       ;
  RE     : TRegEx       ;
  M      : TMatch       ;
  List   : TList<string>;
  Inc    : string       ;
begin
  if not TFile.Exists(ADprojPath) then Exit(nil);
  Content:= TSourceFile.ReadAllText(ADprojPath);
  RE:= TRegEx.Create('<DCCReference\s+Include="([^"]+)"', [roIgnoreCase, roSingleLine]);
  List:= TList<string>.Create;
  try
    M:= RE.Match(Content);
    while M.Success do
    begin
      Inc:= M.Groups[1].Value;
      // Only track .pas/.dpk units; skip .rc, .res, .dfm, etc.
      if SameText(ExtractFileExt(Inc), '.pas') or SameText(ExtractFileExt(Inc), '.dpk') then List.Add(Inc);
      M:= M.NextMatch;
    end;
    Result:= List.ToArray;
  finally
    List.Free;
  end;
end; // function

function FindSiblingProgramFile(const ADprojPath: string): string;
var
  Base     : string;
  Dir      : string;
  Candidate: string;
begin
  Dir:= ExtractFilePath(ADprojPath);
  Base:= ChangeFileExt(ExtractFileName(ADprojPath), '');
  Candidate:= TPath.Combine(Dir, Base + '.dpr');
  if TFile.Exists(Candidate) then Exit(Candidate);
  Candidate:= TPath.Combine(Dir, Base + '.dpk');
  if TFile.Exists(Candidate) then Exit(Candidate);
  Result:= '';
end;

function IsStandardUnitAlias(const AUnitName: string): Boolean;
const
  ALIASES: array[0..4] of string = ('wintypes', 'winprocs', 'dbitypes', 'dbiprocs', 'dbierrs');
var
  I      : Integer;
  LowName: string;
begin
  LowName:= LowerCase(Trim(AUnitName));
  Result:= False;
  for I:= System.Low(ALIASES) to System.High(ALIASES) do
    if LowName = ALIASES[I] then Exit(True);
end;

const
  { Unscoped (pre-XE2) spellings of the scoped RTL/VCL units, so a legacy
    'uses ActiveX, ComObj, CommCtrl;' resolves without a library index. Derived
    MECHANICALLY (2026-10-18, V-D) from the RAD Studio 37.0 source tree: every
    <scope>.<Name>.pas with a single-segment Name, scope in Winapi, System.Win,
    Data.Win, Vcl.Imaging/Touch/Samples/Shell, Vcl, Data, Bde, System. Includes
    the Delphi-classic names that survive only as scoped units (Ole2, OleAuto,
    CommCtrl, ...). Regenerate by the same walk when a new RAD Studio ships. }
  CUnscopedRtlUnits =
    'abaccessibility,accctrl,aclapi,actions,activex,actncolormaps,actnctrls,actnlist,actnman,' +
    'actnmenus,actnpopup,adoconed,adoconst,adodb,adoint,ai,analytics,ansistrings,appanalytics,' +
    'appevnts,applicationmodel,asptlb,axctrls,bandactn,baseimagecollection,bdeconst,beacon,' +
    'bluetooth,bluetoothle,bluetoothwinrt,buttongroup,buttons,calendar,captioneddocktree,' +
    'categorybuttons,character,checklst,classes,clipbrd,cmadmctl,colorgrd,comadmin,comconst,' +
    'comctrls,commctrl,commdlg,commonnames,commontypes,comobj,comobjwrapper,comserv,comstrs,' +
    'comsvcs,consts,contnrs,controllist,controls,convutils,cor,corerror,corhdr,cpl,crtl,curl,' +
    'customizedlg,d2d1,d3d10,d3d10_1,d3d11,d3d11_1,d3d11_2,d3d11_3,d3d11on12,d3d11sdklayers,' +
    'd3d11shader,d3d11shadertracing,d3d12,d3d12sdklayers,d3d12shader,d3dcommon,d3dcompiler,d3dx10,' +
    'd3dx8,d3dx9,datart,dateutils,db,dbactns,dbbdeweb,dbbytebuffer,dbcgrids,dbclientactns,dbcommon,' +
    'dbcommontypes,dbconnadmin,dbconsts,dbctrls,dbgrids,dbjson,dblogdlg,dblookup,dbolectl,dbpwdlg,' +
    'dbtables,dbxcdsreaders,dbxclassregistry,dbxclient,dbxclientresstrs,dbxcommon,dbxcommonindy,' +
    'dbxcommonresstrs,dbxcommontable,dbxcompressionfilter,dbxdataexpressmetadataprovider,' +
    'dbxdatasets,dbxdatasnap,dbxdb2,dbxdb2metadata,dbxdb2metadatareader,dbxdb2metadatawriter,' +
    'dbxdb2readonlymetadata,dbxdbreaders,dbxdelegate,dbxdynalink,dbxdynalinknative,dbxencryption,' +
    'dbxfirebird,dbxfirebirdmetadata,dbxfirebirdmetadatareader,dbxfirebirdmetadatawriter,' +
    'dbxfirebirdreadonlymetadata,dbxhttplayer,dbxinformix,dbxinformixmetadata,' +
    'dbxinformixmetadatareader,dbxinformixmetadatawriter,dbxinformixreadonlymetadata,dbxinterbase,' +
    'dbxinterbasemetadata,dbxinterbasemetadatareader,dbxinterbasemetadatawriter,' +
    'dbxinterbasereadonlymetadata,dbxjson,dbxjsoncommon,dbxjsonreflect,dbxmemoryrow,' +
    'dbxmessagehandlercommon,dbxmessagehandlerjsonclient,dbxmessagehandlerjsoncommon,' +
    'dbxmessagehandlerjsonserver,dbxmessagehandlerserver,dbxmetadatacommandfactory,' +
    'dbxmetadatacommon,dbxmetadatanames,dbxmetadataprovider,dbxmetadatareader,dbxmetadatautil,' +
    'dbxmetadatawriter,dbxmetadatawriterfactory,dbxmssql,dbxmssqlmetadata,dbxmssqlmetadatareader,' +
    'dbxmssqlmetadatawriter,dbxmssqlreadonlymetadata,dbxmysql,dbxmysqlmetadata,' +
    'dbxmysqlmetadatareader,dbxmysqlmetadatawriter,dbxmysqlreadonlymetadata,dbxodbc,' +
    'dbxodbcmetadata,dbxodbcmetadatareader,dbxodbcmetadatawriter,dbxodbcreadonlymetadata,' +
    'dbxodbcresstrs,dbxopenssl,dbxopensslres,dbxoracle,dbxoraclemetadata,dbxoraclemetadatareader,' +
    'dbxoraclemetadatawriter,dbxoraclereadonlymetadata,dbxplatform,dbxpool,dbxsocketchannelnative,' +
    'dbxsqlite,dbxsqlitemetadata,dbxsqlitemetadatareader,dbxsqlitemetadatawriter,' +
    'dbxsqlitereadonlymetadata,dbxsqliteresstrs,dbxsqlscanner,dbxstream,dbxstreamplatform,' +
    'dbxsybaseasa,dbxsybaseasametadata,dbxsybaseasametadatareader,dbxsybaseasametadatawriter,' +
    'dbxsybaseasareadonlymetadata,dbxsybasease,dbxsybaseasemetadata,dbxsybaseasemetadatareader,' +
    'dbxsybaseasemetadatawriter,dbxsybaseasereadonlymetadata,dbxtablefactory,dbxtrace,dbxtransport,' +
    'dbxtransportfilter,dbxtypedtablestorage,ddeman,ddeml,devices,diagnostics,dialogs,direct2d,' +
    'direct3d,direct3d8,direct3d9,directdraw,directinput,directmusic,directplay8,directshow9,' +
    'directsound,diroutln,dlgs,docktabset,drtable,dsutil,dwmapi,dx7todx8,dxdiag,dxfile,dxgi,' +
    'dxgi1_2,dxgi1_3,dxgi1_4,dxgiformat,dxgitype,dxtypes,edge,edgeconst,edgeutils,extactns,' +
    'extctrls,extdlgs,filectrl,firedacjsonconsts,firedacjsonreflect,flatsb,fmtbcd,forms,' +
    'formtabsbar,foundation,functiondiscovery,gaming,gauges,gdipapi,gdipobj,gdiputil,gestureconsts,' +
    'gesturectrls,gesturemgr,gestures,gifconsts,gifimg,globalization,graphics,graphicsrt,graphutil,' +
    'grids,hash,helpintfs,highdpi,hstringiterables,htmlhelpviewer,idantifreeze,ieinterfaces,' +
    'imagecollection,imagehlp,imagelist,imglist,imm,imouse,inifiles,internetexplorer,ioutils,' +
    'ipexport,iphlpapi,iprtrmib,iptypes,isapi,isapi2,jconsts,jpeg,json,jsonconsts,jumplist,' +
    'keyboard,keyboardtypes,knownfolders,listactns,locationapi,lzexpand,management,manipulations,' +
    'mapi,mask,masks,maskutils,math,media,menus,messages,messaging,mlang,mmsystem,mplayer,msctf,' +
    'mshtmhst,msinkaut,msinkaut15,msxml,msxmlintf,mtsobj,mtx,multimon,navview,nb30,netconsts,' +
    'netencoding,networking,notification,numberbox,objauto,objcomauto,objectarray,odbc,ole2,oleacc,' +
    'oleauto,oleconst,olecontrols,olectl,olectnrs,olectrls,oledb,oledlg,oleserver,oleservers,' +
    'opengl,openglext,outline,peninputpanel,penwin,perception,permissions,' +
    'platformdefaultstyleactnctrls,pngimage,pnglang,portabledevicetypes,printers,propkey,propsys,' +
    'psapi,pushnotification,qos,recerror,registry,regstr,regularexpressions,regularexpressionsapi,' +
    'regularexpressionsconsts,regularexpressionscore,richedit,rpmalloc,rtlconsts,rtscom,rtti,' +
    'scktcomp,security,sensors,sensorsapi,servicesrt,shadowwnd,sharecontract,sharemem,' +
    'shellanimations,shellapi,shellconsts,shellctrls,shellscaling,shfolder,shlobj,shlwapi,' +
    'simplesharemem,skia,smintf,spellcheck,spin,sqlconst,sqlexpr,sqlite,sqltimst,startupcopy,' +
    'stdactnmenus,stdactns,stdconvs,stdctrls,stdstyleactnctrls,stdvcl,storage,structuredquery,' +
    'structuredquerycondition,strutils,styleapi,stylebitmap,styles,svcmgr,syncobjs,sysconst,' +
    'sysstyles,systemrt,sysutils,tabnotbk,tabs,tabview,taskbar,taskbarcore,themedactnctrls,themes,' +
    'threading,timespan,titlebarctrls,tlhelp32,toolwin,tpcshrd,types,typinfo,ui,uiactrlprovider,' +
    'uiautomation,uiconsts,uitypes,urlmon,userenv,uxtheme,valedit,varcmplx,varconv,variants,' +
    'varutils,vclcom,vdbconsts,viewctrlutil,virtualimage,virtualimagelist,vulkan,wbem,webrt,' +
    'webview2,wicimageinit,widestrings,widestrutils,wincodec,wincred,windows,windowsstore,' +
    'winhelpviewer,winhttp,wininet,winrt,winrtmetadata,winsafer,winsock,winsock2,winspool,winsvc,' +
    'winxcalendars,winxctrls,winxpanels,winxpickers,wmf9,wtsapi32,xpactnctrls,xpman,' +
    'xpstyleactnctrls,zip,zlib,zlibconst';

var
  GUnscopedRtlUnits: THashSet<string>;

function IsUnscopedRtlUnit(const ALowName: string): Boolean;
var
  Name: string;
begin
  if GUnscopedRtlUnits = nil then
  begin
    GUnscopedRtlUnits:= THashSet<string>.Create;
    for Name in CUnscopedRtlUnits.Split([',']) do
      GUnscopedRtlUnits.Add(Name);
  end;
  Result:= GUnscopedRtlUnits.Contains(ALowName);
end;

function IsRtlNamespaceUnit(const AUnitName: string): Boolean;
const
  NS: array[0..8] of string = ('system.', 'vcl.', 'fmx.', 'winapi.', 'data.', 'datasnap.', 'soap.', 'web.', 'firedac.');
  BARE: array[0..14] of string = ('system', 'sysinit', 'forms', 'sysutils', 'classes',
    'windows', 'messages', 'variants', 'graphics', 'controls', 'dialogs', 'menus',
    'stdctrls', 'math', 'types');
var
  LowName: string;
  I      : Integer;
begin
  LowName:= LowerCase(Trim(AUnitName));
  Result:= False;
  for I:= System.Low(NS) to System.High(NS) do
    if StartsText(NS[I], LowName) then Exit(True);
  for I:= System.Low(BARE) to System.High(BARE) do
    if LowName = BARE[I] then Exit(True);
  Result:= IsUnscopedRtlUnit(LowName);
end;

function ResolveUsedUnit(const AUnitName: string;
  const AIsProjectMember, AIsInLibrary: TFunc<string, Boolean>): TUnitResolution;
var
  Norm: string;
begin
  Result.Resolvable:= False;
  Result.Via       := urvNone;
  Norm:= NormUnit(AUnitName);
  if Norm = '' then Exit;
  if Assigned(AIsProjectMember) and AIsProjectMember(Norm) then
    begin Result.Resolvable:= True;
    Result.Via:= urvProjectMember;
    Exit; end;
  if Assigned(AIsInLibrary) and AIsInLibrary(Norm) then
    begin Result.Resolvable:= True;
    Result.Via:= urvLibrary;
    Exit; end;
  if IsStandardUnitAlias(AUnitName) then
    begin Result.Resolvable:= True;
    Result.Via:= urvAlias;
    Exit; end;
  if IsRtlNamespaceUnit(AUnitName) then
    begin Result.Resolvable:= True;
    Result.Via:= urvRtlNamespace;
    Exit; end;
end;

initialization

finalization
  GUnscopedRtlUnits.Free;

end.
