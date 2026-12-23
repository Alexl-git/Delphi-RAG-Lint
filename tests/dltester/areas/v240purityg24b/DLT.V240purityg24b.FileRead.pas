unit DLT.V240purityg24b.FileRead;

/// <summary>2.4 PURITYG24B: the purity stage does not score a read of the file system or a SQL read as writing
/// global state. A routine whose body only queries and reads files (TFile.Exists / GetSize / ReadAllText,
/// AssignFile + Reset + Readln) or reads SQL gets `?` (not proven free) with a `reads ...` witness, never `g`, so
/// side-effect-in-short-circuit is silent on `Ok and HasCfg(P)`. Positive controls stay `g` and fire: a routine
/// that writes a file (TFile.WriteAllText), deletes one (TFile.Delete), opens a TStreamWriter, or Rewrites a text
/// file; a routine that calls a SysUtils writer (System.SysUtils.DeleteFile, ForceDirectories, INTRES24); and a routine that reads a file AND writes a global.</summary>
/// <remarks>Spawned engine; index --deep, then lint-all --library-db none with the rule enabled. The unbound call
/// RunSql(..) carries the SQL text. Line numbers are found in the fixture text, so a moved line cannot hide a
/// finding. Category v240purityg24b.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Read-only external I/O is not a global write; file writes still are.</summary>
  [TestFixture]
  [Category('v240purityg24b')]
  TDLTV240purityg24bFileReadTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, reads the summaries and runs the rule once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V240purityg24bCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  CT_SRC =
    'unit IoFx;'#10#10'interface'#10#10'uses'#10'  System.SysUtils, System.IOUtils, System.Classes;'#10#10 +
    'var'#10'  GHits: Integer;'#10#10 +
    'function HasCfg(const P: string): Boolean;'#10 +
    'function LoadText(const P: string): Boolean;'#10 +
    'function ReadFirst(const P: string): Boolean;'#10 +
    'function CountRows: Boolean;'#10 +
    'function SaveCfg(const P: string): Boolean;'#10 +
    'function ClearLog(const P: string): Boolean;'#10 +
    'function StreamLog(const P: string): Boolean;'#10 +
    'function RewriteLog(const P: string): Boolean;'#10 +
    'function ReadAndBump(const P: string): Boolean;'#10 +
    'function PurgeOld(const P: string): Boolean;'#10 +
    'function MakeDir(const P: string): Boolean;'#10 +
    'procedure Run(Ok: Boolean; const P: string);'#10#10 +
    'implementation'#10#10 +
    'function HasCfg(const P: string): Boolean;'#10'begin'#10 +
    '  Result:= TFile.Exists(P) and (TFile.GetSize(P) > 0);'#10'end;'#10#10 +
    'function LoadText(const P: string): Boolean;'#10'begin'#10 +
    '  Result:= Length(TFile.ReadAllText(P)) > 0;'#10'end;'#10#10 +
    'function ReadFirst(const P: string): Boolean;'#10'var'#10'  F: TextFile;'#10'  S: string;'#10'begin'#10 +
    '  AssignFile(F, P);'#10'  Reset(F);'#10'  Readln(F, S);'#10'  CloseFile(F);'#10'  Result:= S <> '''';'#10 +
    'end;'#10#10 +
    'function CountRows: Boolean;'#10'begin'#10 +
    '  RunSql(''SELECT ID FROM ITEMS WHERE ID > 0'');'#10'  Result:= True;'#10'end;'#10#10 +
    'function SaveCfg(const P: string): Boolean;'#10'begin'#10 +
    '  TFile.WriteAllText(P, ''x'');'#10'  Result:= True;'#10'end;'#10#10 +
    'function ClearLog(const P: string): Boolean;'#10'begin'#10 +
    '  if TFile.Exists(P) then TFile.Delete(P);'#10'  Result:= True;'#10'end;'#10#10 +
    'function StreamLog(const P: string): Boolean;'#10'var'#10'  W: TStreamWriter;'#10'begin'#10 +
    '  W:= TStreamWriter.Create(P);'#10'  W.Free;'#10'  Result:= True;'#10'end;'#10#10 +
    'function RewriteLog(const P: string): Boolean;'#10'var'#10'  F: TextFile;'#10'begin'#10 +
    '  AssignFile(F, P);'#10'  Rewrite(F);'#10'  CloseFile(F);'#10'  Result:= True;'#10'end;'#10#10 +
    'function ReadAndBump(const P: string): Boolean;'#10'begin'#10 +
    '  Result:= TFile.Exists(P);'#10'  GHits:= GHits + 1;'#10'end;'#10#10 +
    'function PurgeOld(const P: string): Boolean;'#10'begin'#10 +
    '  Result:= TFile.Exists(P) and System.SysUtils.DeleteFile(P);'#10'end;'#10#10 +
    'function MakeDir(const P: string): Boolean;'#10'begin'#10 +
    '  Result:= TDirectory.Exists(P) or ForceDirectories(P);'#10'end;'#10#10 +
    'procedure Run(Ok: Boolean; const P: string);'#10'var'#10'  X: Integer;'#10'begin'#10'  X:= 0;'#10 +
    '  if Ok and HasCfg(P) then X:= 1;'#10 +
    '  if Ok and LoadText(P) then X:= 2;'#10 +
    '  if Ok and ReadFirst(P) then X:= 3;'#10 +
    '  if Ok and CountRows then X:= 4;'#10 +
    '  if Ok and SaveCfg(P) then X:= 5;'#10 +
    '  if Ok and ClearLog(P) then X:= 6;'#10 +
    '  if Ok and StreamLog(P) then X:= 7;'#10 +
    '  if Ok and RewriteLog(P) then X:= 8;'#10 +
    '  if Ok and ReadAndBump(P) then X:= 9;'#10 +
    '  if X > 0 then X:= 0;'#10'end;'#10#10'end.'#10;

function LineOf(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
  begin
    if pLines[I].Contains(pNeedle) then
    begin
      Exit(I + 1);
    end;
  end;
end;

/// <summary>The finding lines of pRule in pOut, as ',n,m,' (a line number per finding).</summary>
function HitLines(const pOut, pRule: string): string;
begin
  var Rx: TRegEx:= TRegEx.Create('\((\d+),\d+\):|:(\d+):\d+\s+\[');
  var Sb: TStringBuilder:= TStringBuilder.Create(',');
  try
    for var L: string in pOut.Split([#10]) do
    begin
      if L.Contains(pRule) then
      begin
        var M: TMatch:= Rx.Match(L);
        if M.Success then
        begin
          for var G: Integer:= 1 to M.Groups.Count - 1 do
          begin
            Sb.Append(M.Groups[G].Value);
          end;
        end;
        Sb.Append(',');
      end;
    end;
    Result:= Sb.ToString;
  finally
    Sb.Free;
  end;
end;

/// <summary>The stored effect_summary of routine pName in the sql output pOut ('NAME=summary' rows); '#' when the
/// row is missing.</summary>
function SummaryOf(const pOut, pName: string): string;
begin
  var M: TMatch:= TRegEx.Match(pOut, '(?m)^\s*' + pName + '=(\S*)');
  Result:= if M.Success then M.Groups[1].Value else '#';
end;

procedure TDLTV240purityg24bFileReadTest.SetupFixture;
const
  CSesc = 'side-effect-in-short-circuit';
  COutHead = 900; { characters of the tool output shown in a failure message }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v240purityg24b');
  try
    Fx.Put('src\IoFx.pas', CT_SRC);
    var Db: string:= Fx.P('io.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    var Q: TC4Res:= Fx.Run(['sql', '--db', Db, '--query',
      'SELECT s.name || ''='' || COALESCE(f.effect_summary, '''') AS row FROM symbol_facts f ' +
      'JOIN symbols s ON s.id = f.symbol_id WHERE s.kind = ''function'' ORDER BY s.name']);
    { id, routine, expected 'g' in its summary 1/0 }
    var Sums: TArray<TArray<string>>:= [
      ['sum_file_query_not_global', 'HasCfg', '0'],
      ['sum_file_readall_not_global', 'LoadText', '0'],
      ['sum_text_reset_not_global', 'ReadFirst', '0'],
      ['sum_sql_read_not_global', 'CountRows', '0'],
      ['sum_file_write_global', 'SaveCfg', '1'],
      ['sum_file_delete_global', 'ClearLog', '1'],
      ['sum_rewrite_global', 'RewriteLog', '1'],
      ['sum_read_and_bump_global', 'ReadAndBump', '1'],
      { INTRES24: a SysUtils file-system writer (qualified or bare) beside a TFile / TDirectory query stays g }
      ['sum_sysutils_deletefile_global', 'PurgeOld', '1'],
      ['sum_sysutils_forcedirectories_global', 'MakeDir', '1']];
    for var C: TArray<string> in Sums do
    begin
      var S: string:= SummaryOf(Q.Out, C[1]);
      var HasG: Boolean:= (',' + S + ',').Contains(',g,');
      FRec.Add(C[0], (S <> '#') and (HasG = (C[2] = '1')), C[1] + ' effect_summary ''' + S + ''' sql out ' +
        Copy(Q.Out, 1, COutHead));
    end;
    var Src: TArray<string>:= Fx.Text('src\IoFx.pas').Replace(#13, '').Split([#10]);
    var Lint: TC4Res:= Fx.Run(['lint-all', '--db', Db, '--library-db', 'none', '--enable', CSesc]);
    var Hits: string:= HitLines(Lint.Out, CSesc);
    { id, needle, expected 1/0, what }
    var Cases: TArray<TArray<string>>:= [
      ['sesc_file_query_silent', 'Ok and HasCfg(P)', '0', 'HasCfg (TFile.Exists / GetSize)'],
      ['sesc_file_readall_silent', 'Ok and LoadText(P)', '0', 'LoadText (TFile.ReadAllText)'],
      ['sesc_text_reset_silent', 'Ok and ReadFirst(P)', '0', 'ReadFirst (AssignFile / Reset / Readln)'],
      ['sesc_sql_read_silent', 'Ok and CountRows', '0', 'CountRows (SELECT)'],
      ['sesc_file_write_fires', 'Ok and SaveCfg(P)', '1', 'SaveCfg (TFile.WriteAllText)'],
      ['sesc_file_delete_fires', 'Ok and ClearLog(P)', '1', 'ClearLog (TFile.Delete)'],
      ['sesc_stream_writer_fires', 'Ok and StreamLog(P)', '1', 'StreamLog (TStreamWriter)'],
      ['sesc_rewrite_fires', 'Ok and RewriteLog(P)', '1', 'RewriteLog (Rewrite)'],
      ['sesc_read_and_bump_fires', 'Ok and ReadAndBump(P)', '1', 'ReadAndBump (file read + global write)']];
    for var C: TArray<string> in Cases do
    begin
      var Ln: Integer:= LineOf(Src, C[1]);
      var Hit: Boolean:= Hits.Contains(',' + IntToStr(Ln) + ',');
      FRec.Add(C[0], (Ln > 0) and (Hit = (C[2] = '1')), C[3] + (if Hit then ' flagged' else ' not flagged') +
        ' (line ' + IntToStr(Ln) + '), hits ' + Hits + ' out ' + Copy(Lint.Out, 1, COutHead));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV240purityg24bFileReadTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV240purityg24bFileReadTest.V240purityg24bCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V240purityg24bCheck', ['index', 'sum_file_query_not_global', 'sum_file_readall_not_global',
    'sum_text_reset_not_global', 'sum_sql_read_not_global', 'sum_file_write_global', 'sum_file_delete_global',
    'sum_rewrite_global', 'sum_read_and_bump_global', 'sum_sysutils_deletefile_global',
    'sum_sysutils_forcedirectories_global', 'sesc_file_query_silent', 'sesc_file_readall_silent',
    'sesc_text_reset_silent', 'sesc_sql_read_silent', 'sesc_file_write_fires', 'sesc_file_delete_fires',
    'sesc_stream_writer_fires', 'sesc_rewrite_fires', 'sesc_read_and_bump_fires']);
  TDUnitX.RegisterTestFixture(TDLTV240purityg24bFileReadTest);

end.
