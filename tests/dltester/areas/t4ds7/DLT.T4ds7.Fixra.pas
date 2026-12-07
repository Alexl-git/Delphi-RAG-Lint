unit DLT.T4ds7.Fixra;

/// <summary>Twin of run_v156_FIXRA.ps1: taint walker drops value rows (an Integer parameter written to a field / unit variable is no taint carrier, the string twin still fires), the extractor-version guard hashes the row-writing units (touch makes it FAIL, touch outside the surface does not), and the ValClass doc-comment names the readers it describes.</summary>
/// <remarks>All 17 checks (1:1). F1 indexes tests\fixtures\v156-fixra and runs lint-all; F4 stages the guard plus the hashed source folders under the scratch folder (a pwsh child runs the guard); F7 reads three repo sources. Spawned engine. Category t4ds7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_FIXRA.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds7')]
  TDLT4ds7FixraTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FixraCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.RegularExpressions,
  System.Generics.Collections;

function RunGuard(const pGuard: string; out pCode: Integer): string;
begin
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', pGuard], '', 600000);  // dl:ok large-magic-number@3453 -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
  pCode:= R.ExitCode;
  Result:= R.Both;
end;

function AtLine(const pAll: TArray<TTwinFind>; pLine: Integer): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if (F.Line = pLine) and F.Rule.StartsWith('taint-') then
      Result:= Result + [F];
end;

procedure TDLT4ds7FixraTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds7fixra');
  try
    // F1
    var Src: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo('tests\fixtures\v156-fixra\uFixRA.pas'));
    var LineOf: TFunc<string, Integer>:= function(pMarker: string): Integer
      begin
        for var I: Integer:= 0 to High(Src) do
          if Src[I].Contains('{ ' + pMarker + ' }') then
            Exit(I + 1);
        raise Exception.Create('marker ' + pMarker + ' not in the fixture');  // dl:ok raise-bare-exception@87ce -- REVIEWED 2026-12-06 DTEST4D: runner FATAL: a marker or fixture is missing, the whole twin run is invalid
      end;
    Fx.CopyFixture('tests\fixtures\v156-fixra', 'fx');
    var Db: string:= Fx.P('fx.sqlite');
    TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]);
    var All: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--quiet']);
    for var M: string in ['FIELDSTR', 'GLOBSTR'] do
    begin
      var C: TArray<TTwinFind>:= AtLine(All, LineOf(M));
      FRec.Add('F1 POSITIVE CONTROL: the string twin (' + M + ') still fires taint-path-traversal', (Length(C) >= 1) and (C[0].Rule = 'taint-path-traversal'), 'got ' + IntToStr(Length(C)));
    end;
    for var M: string in ['FIELDINT', 'GLOBINT'] do
      FRec.Add('F1 a value row written to a field / global is no taint carrier (' + M + ')', Length(AtLine(All, LineOf(M))) = 0, 'a finding fired');
    // F4
    var Stage: string:= Fx.P('guard');
    for var D: string in ['src\parser', 'src\preprocess', 'src\index', 'src\doc', 'src\analysis', 'src\storage', 'src\lint'] do
      TDirectory.Copy(TDLPaths.Repo(D), Stage + '\' + D);
    for var F: string in ['src\core\DRagLint.Core.Indexer.pas', 'src\core\DRagLint.Core.Model.pas', 'src\cli\DRagLint.CLI.pas', 'tests\autotest\run_extractor_version_guard.ps1'] do
    begin
      TDirectory.CreateDirectory(ExtractFilePath(Stage + '\' + F));
      TFile.Copy(TDLPaths.Repo(F), Stage + '\' + F, True);
    end;
    var Guard: string:= Stage + '\tests\autotest\run_extractor_version_guard.ps1';
    var Base: string:= Stage + '\tests\extractor-version.baseline';
    TFile.WriteAllText(Base, '0.0.0|0'#10, TEncoding.ASCII);
    var Code: Integer;
    var Out0: string:= RunGuard(Guard, Code);
    var Mt: TMatch:= TRegEx.Match(Out0, '(?m)^\s+(\d+\.\d+\.\d+[^\s|]*\|[0-9a-f]{64})\s*$');
    FRec.Add('F4 staging: the guard printed the current baseline line', Mt.Success and (Mt.Groups[1].Value <> ''), Out0);
    TFile.WriteAllText(Base, Mt.Groups[1].Value + #10, TEncoding.ASCII);
    var Out1: string:= RunGuard(Guard, Code);
    FRec.Add('F4 POSITIVE CONTROL: the untouched staged tree passes', Code = 0, Out1);
    for var Rel: string in ['src\analysis\DRagLint.Analysis.Cfg.pas', 'src\doc\DRagLint.Doc.SymbolFacts.pas'] do
    begin
      var P: string:= Stage + '\' + Rel;
      var Orig: TBytes:= TFile.ReadAllBytes(P);
      try
        TFile.WriteAllBytes(P, Orig + TEncoding.ASCII.GetBytes('touched'#13#10));
        RunGuard(Guard, Code);
        FRec.Add('F4 a touched ' + Rel + ' makes the guard FAIL', Code <> 0, 'guard stayed green');
      finally
        TFile.WriteAllBytes(P, Orig);
      end;
    end;
    var LintFiles: TArray<string>:= TDirectory.GetFiles(Stage + '\src\lint', '*.pas');
    TArray.Sort<string>(LintFiles);
    var LintPas: string:= LintFiles[0];
    var OrigL: TBytes:= TFile.ReadAllBytes(LintPas);
    try
      TFile.WriteAllBytes(LintPas, OrigL + TEncoding.ASCII.GetBytes('touched'#13#10));
      var OutL: string:= RunGuard(Guard, Code);
      FRec.Add('F4 control: a touched src\lint unit (outside the surface) leaves the guard green', Code = 0, OutL);
    finally
      TFile.WriteAllBytes(LintPas, OrigL);
    end;
    // F7
    var Model: string:= TFile.ReadAllText(TDLPaths.Repo('src\core\DRagLint.Core.Model.pas'), TEncoding.ANSI);
    var Doc: string:= TRegEx.Match(Model, '1\.56 B3: the value class of the flowing value.*?</summary>', [roSingleLine]).Value;
    FRec.Add('F7 doc-comment: ValClass '''' is the pre-1.56 set INCLUDING the legacy twin of a classed row', Doc.Contains('legacy twin'), 'doc silent about the twin');
    for var Reader: string in ['RowsOf', 'GetFieldWriters', 'CollectArguments', 'Charts.Q.ValueFlow', 'TUnitReader.LoadFlows'] do
      FRec.Add('F7 doc-comment names the reader ' + Reader, Doc.Contains(Reader), 'not named');
    var Lin: string:= TFile.ReadAllText(TDLPaths.Repo('src\sql\DRagLint.FieldRepo.Lineage.pas'), TEncoding.ANSI);
    var Ld: string:= TRegEx.Match(Lin, 'procedure TUnitReader\.LoadFlows;.*?\r\nend;', [roSingleLine]).Value;
    FRec.Add('F7 lineage LoadFlows reads both row sets as the doc-comment says (no val_class condition in its SQL)', (Ld.Length > 0) and not TRegEx.IsMatch(Ld, 'val_class', [roIgnoreCase]) and Doc.Contains('reads BOTH sets'), 'LoadFlows filters, or the doc says otherwise');
    var Hb: string:= TFile.ReadAllText(TDLPaths.Repo('src\query\DRagLint.Query.HappensBefore.Events.pas'), TEncoding.ANSI);
    FRec.Add('F7 control: HappensBefore CollectArguments filters val_class = '''' (the doc-comment says so)', Hb.Contains('d.val_class = '''''''''), 'filter gone');
  finally
    Fx.Free;
  end;
end;


procedure TDLT4ds7FixraTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds7FixraTest.T1FixraCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FixraCheck', [
    'F4 staging: the guard printed the current baseline line',
    'F4 POSITIVE CONTROL: the untouched staged tree passes',
    'F4 control: a touched src\lint unit (outside the surface) leaves the guard green',
    'F7 doc-comment: ValClass '''' is the pre-1.56 set INCLUDING the legacy twin of a classed row',
    'F7 lineage LoadFlows reads both row sets as the doc-comment says (no val_class condition in its SQL)',
    'F7 control: HappensBefore CollectArguments filters val_class = '''' (the doc-comment says so)',
    'F1 POSITIVE CONTROL: the string twin (FIELDSTR) still fires taint-path-traversal',
    'F1 POSITIVE CONTROL: the string twin (GLOBSTR) still fires taint-path-traversal',
    'F1 a value row written to a field / global is no taint carrier (FIELDINT)',
    'F1 a value row written to a field / global is no taint carrier (GLOBINT)',
    'F4 a touched src\analysis\DRagLint.Analysis.Cfg.pas makes the guard FAIL',
    'F4 a touched src\doc\DRagLint.Doc.SymbolFacts.pas makes the guard FAIL',
    'F7 doc-comment names the reader RowsOf',
    'F7 doc-comment names the reader GetFieldWriters',
    'F7 doc-comment names the reader CollectArguments',
    'F7 doc-comment names the reader Charts.Q.ValueFlow',
    'F7 doc-comment names the reader TUnitReader.LoadFlows']);
  TDUnitX.RegisterTestFixture(TDLT4ds7FixraTest);

end.