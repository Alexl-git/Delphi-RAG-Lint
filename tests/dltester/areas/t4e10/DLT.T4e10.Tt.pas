unit DLT.T4e10.Tt;

/// <summary>DTEST4E slice t4e10: helpers shared by the twins of run_v167_TT1.ps1 and run_v167_TT2.ps1 (the table-tools `repo` verbs on a
/// scratch repository): an engine call with LF-normalised output, the runners' Line / Has / Count / BlockOf / ItemOf text helpers,
/// the schema-8 repository maker and the DFM load checker (tests\tools\checkers\DfmLoadCheck.dpr, built through the compile gate).</summary>
/// <remarks>Engine calls take the process route (TT4e10Fx). The checker build holds one TT4eDcc.Slot (TT4e10.GatedBat). Not thread-safe.</remarks>

interface

uses
  DLT.T4e10.Common;

type
  /// <summary>Exit code and LF-normalised output of an engine call.</summary>
  TTtRes = record
    /// <summary>Process exit code.</summary>
    Code: Integer;
    /// <summary>Stdout + stderr, line ends as LF.</summary>
    Out: string;
  end;

  /// <summary>A read-dfm / read-grid call: repository, DFM file, extra arguments.</summary>
  TTtRead = reference to function(const pRepo, pDfm: string; const pMore: array of string): TTtRes;

  /// <summary>A write-grid call: repository, DFM file, view, extra arguments.</summary>
  TTtView = reference to function(const pRepo, pDfm, pView: string; const pMore: array of string): TTtRes;

  /// <summary>Static helpers of the TT twins.</summary>
  TTt = class
  public
    /// <summary>Concatenates two argument lists.</summary>
    /// <param name="pA">First part.</param>
    /// <param name="pB">Second part.</param>
    /// <returns>pA followed by pB.</returns>
    class function Cat(const pA, pB: array of string): TArray<string>;
    /// <summary>The runners' Run: one engine call in the scratch folder.</summary>
    /// <param name="pFx">Scratch folder owner.</param>
    /// <param name="pArgs">Engine arguments.</param>
    /// <returns>Exit code and output.</returns>
    class function Eng(pFx: TT4e10Fx; const pArgs: array of string): TTtRes;
    /// <summary>The runners' Line: the text after "[n] " of the change line that starts with pHead.</summary>
    /// <param name="pOut">Engine output.</param>
    /// <param name="pHead">Line head.</param>
    /// <returns>The line text; '' when absent.</returns>
    class function Line(const pOut, pHead: string): string;
    /// <summary>The runners' Count: occurrences of a literal.</summary>
    /// <param name="pText">Text.</param>
    /// <param name="pWhat">Literal.</param>
    /// <returns>Count.</returns>
    class function Count(const pText, pWhat: string): Integer;
    /// <summary>The runners' BlockOf: the `object NAME:` .. matching `end` block of a DFM text.</summary>
    /// <param name="pText">DFM text.</param>
    /// <param name="pName">Object name.</param>
    /// <returns>The block; '' when absent.</returns>
    class function BlockOf(const pText, pName: string): string;
    /// <summary>TT-2 ItemOf: the item of a TDBGrid Columns collection whose FieldName is pField.</summary>
    /// <param name="pText">DFM text.</param>
    /// <param name="pField">Field name.</param>
    /// <returns>The item; '' when absent.</returns>
    class function ItemOf(const pText, pField: string): string;
    /// <summary>The runners' Text: a file read as Latin1.</summary>
    /// <param name="pPath">File.</param>
    /// <returns>The text.</returns>
    class function Txt(const pPath: string): string;
    /// <summary>The runners' Schema8: a schema-8 copy of the EMPTY repository pFrom (SQL backup, version set to 8, schema-9 and schema-10 tables dropped, restored).</summary>
    /// <param name="pFx">Scratch folder owner.</param>
    /// <param name="pFrom">Empty schema-10 repository.</param>
    /// <param name="pTo">Target repository.</param>
    /// <returns>The restore result.</returns>
    class function Schema8(pFx: TT4e10Fx; const pFrom, pTo: string): TTtRes;
    /// <summary>Builds tests\tools\checkers\DfmLoadCheck.dpr (dcc64, gated) into a scratch subfolder.</summary>
    /// <param name="pFx">Scratch folder owner.</param>
    /// <returns>The exe path; '' when it could not be built.</returns>
    class function BuildChecker(pFx: TT4e10Fx): string;  // dl:ok parameter-type-too-wide@ec75 -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
    /// <summary>Test-DfmLoads: the FAIL lines of the checker over the files.</summary>
    /// <param name="pExe">Checker exe ('' = could not be built).</param>
    /// <param name="pPaths">DFM files.</param>
    /// <returns>The FAIL lines, joined with '; '; '' when every file loads.</returns>
    class function DfmFails(const pExe: string; const pPaths: array of string): string;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T2c4.Common;

class function TTt.Cat(const pA, pB: array of string): TArray<string>;
begin
  SetLength(Result, Length(pA) + Length(pB));
  for var I: Integer:= 0 to High(pA) do
    Result[I]:= pA[I];
  for var I: Integer:= 0 to High(pB) do
    Result[Length(pA) + I]:= pB[I];
end;

class function TTt.Eng(pFx: TT4e10Fx; const pArgs: array of string): TTtRes;
begin
  var R: TC4Res:= pFx.Run(pArgs);
  Result.Code:= R.Code;
  Result.Out:= R.Out.Replace(#13#10, #10);
end;

class function TTt.Line(const pOut, pHead: string): string;
begin
  var M: TMatch:= TRegEx.Match(pOut, '^\[\d+\] (' + TRegEx.Escape(pHead) + '[^\n]*)$', [roMultiLine]);
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

class function TTt.Count(const pText, pWhat: string): Integer;
begin
  Result:= TRegEx.Matches(pText, TRegEx.Escape(pWhat)).Count;
end;

class function TTt.BlockOf(const pText, pName: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '^( *)object ' + TRegEx.Escape(pName) + ':.*?^\1end\r?$', [roMultiLine, roSingleLine]);
  Result:= (if M.Success then M.Value else '');
end;

class function TTt.ItemOf(const pText, pField: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '^( +)item\r?\n(?:(?!^\1item\r?\n).)*?FieldName = ''' + TRegEx.Escape(pField) + '''.*?^\1end',
    [roMultiLine, roSingleLine]);
  Result:= (if M.Success then M.Value else '');
end;

class function TTt.Txt(const pPath: string): string;
begin
  Result:= TT4e10.GetText(pPath);
end;

class function TTt.Schema8(pFx: TT4e10Fx; const pFrom, pTo: string): TTtRes;
begin
  var F: string:= pFx.P('s8-' + TGUID.NewGuid.ToString.Replace('{', '').Replace('}', '').Replace('-', '') + '.sql');
  Eng(pFx, ['repo', 'backup', '--repo', pFrom, '--format', 'sql', '--output', F]);
  var T: string:= Txt(F);
  T:= TRegEx.Replace(T, '^-- DLREPO-SQL 15', '-- DLREPO-SQL 8', [roMultiLine]);
  T:= TRegEx.Replace(T, '^CREATE TABLE "DL_DATASET_HOMES"[^\n]*\n', '', [roMultiLine]);
  T:= TRegEx.Replace(T, '^-- end DL_DATASET_HOMES 0\r?\n', '', [roMultiLine]);
  T:= TRegEx.Replace(T, '^CREATE TABLE "DL_FIELD_PROVENANCE"[^\n]*\n', '', [roMultiLine]);
  T:= TRegEx.Replace(T, '^-- end DL_FIELD_PROVENANCE 0\r?\n', '', [roMultiLine]);
  T:= TRegEx.Replace(T, '^CREATE TABLE "DL_GRID_VIEW_EVENTS"[^\n]*\n', '', [roMultiLine]);
  T:= TRegEx.Replace(T, '^-- end DL_GRID_VIEW_EVENTS 0\r?\n', '', [roMultiLine]);
  T:= TRegEx.Replace(T, '^CREATE TABLE "DL_DATASET_ORIGINS"[^\n]*\n', '', [roMultiLine]);
  T:= TRegEx.Replace(T, '^-- end DL_DATASET_ORIGINS 0\r?\n', '', [roMultiLine]);
  T:= TRegEx.Replace(T, '^CREATE TABLE "DL_EVENT_SIDES"[^\n]*\n', '', [roMultiLine]);
  T:= TRegEx.Replace(T, '^CREATE TABLE "DL_DATASET_EVENTS"[^\n]*\n', '', [roMultiLine]);
  T:= TRegEx.Replace(T, '^-- end DL_EVENT_SIDES 0\r?\n', '', [roMultiLine]);
  T:= TRegEx.Replace(T, '^-- end DL_DATASET_EVENTS 0\r?\n', '', [roMultiLine]);
  T:= T.Replace('"DESTTABLE" VARCHAR(68) CHECK (length("DESTTABLE") <= 68)', '"DESTTABLE" VARCHAR(35) CHECK (length("DESTTABLE") <= 35)');
  T:= T.Replace('VALUES (''schema_version'', ''15'')', 'VALUES (''schema_version'', ''8'')');
  TFile.WriteAllText(F, T, TEncoding.ASCII);
  Result:= Eng(pFx, ['repo', 'restore', '--repo', pTo, '--in', F, '--format', 'sql']);
end;

class function TTt.BuildChecker(pFx: TT4e10Fx): string;
begin
  var Dir: string:= pFx.P('dfmchk');
  TDirectory.CreateDirectory(Dir);
  TFile.Copy(TDLPaths.Repo('tests\tools\checkers\DfmLoadCheck.dpr'), TPath.Combine(Dir, 'DfmLoadCheck.dpr'), True);
  TT4e10.GatedBat(Dir, 'build_chk.bat', ['cd /d "' + Dir + '"', 'dcc64 -Q -B -NSSystem DfmLoadCheck.dpr']);
  Result:= TPath.Combine(Dir, 'DfmLoadCheck.exe');
  if not TFile.Exists(Result) then
    Result:= '';
end;

class function TTt.DfmFails(const pExe: string; const pPaths: array of string): string;
begin
  if pExe = '' then
    Exit('FAIL <checker>: DfmLoadCheck.exe could not be built (rsvars.bat / dcc64)');
  Result:= '';
  for var L: string in TDLProcess.Run(pExe, pPaths).Both.Replace(#13#10, #10).Split([#10], TStringSplitOptions.ExcludeEmpty) do
    if L.StartsWith('FAIL ') then
      Result:= Result + (if Result = '' then '' else '; ') + L;
end;

end.
