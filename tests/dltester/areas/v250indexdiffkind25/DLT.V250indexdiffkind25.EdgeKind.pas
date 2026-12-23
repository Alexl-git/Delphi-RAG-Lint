unit DLT.V250indexdiffkind25.EdgeKind;

/// <summary>index_db_diff.ps1 must see a change in ANY column of a compared table. Two databases indexed from one tiny unit differ
/// only in call_edges.edge_kind (call vs address): the tool must exit 1, name the table and print the per-column line for edge_kind.
/// Controls: identical databases -> exit 0 IDENTICAL; a column no select or exemption covers (a synthetic call_edges.zz_ctl added to
/// both) -> exit 2 naming it, so the coverage check itself can fail.</summary>
/// <remarks>Category v250indexdiffkind25. Needs pwsh on PATH and the engine (TDLEngine). The databases are built once in
/// SetupFixture under TDLTemp.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>index_db_diff.ps1 column coverage.</summary>
  [TestFixture]
  [Category('v250indexdiffkind25')]
  TDLV250indexdiffkind25EdgeKindTest = class
  strict private
    FDir: string;
    function DiffCode(const pA, pB: string; out pText: string): Integer;
  public
    /// <summary>Indexes the one-unit fixture into dbA.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Control: a database and its byte copy are IDENTICAL (exit 0).</summary>
    [Test] procedure IdenticalDatabasesAreIdentical;
    /// <summary>RED on the base tool: only edge_kind differs, the tool must say so.</summary>
    [Test] procedure EdgeKindOnlyChangeIsReported;
    /// <summary>Control: a column nothing covers stops the tool with exit 2 naming it.</summary>
    [Test] procedure UncoveredColumnStopsTheTool;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Engine,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  UNIT_TEXT = 'unit U;' + #13#10 + 'interface' + #13#10 + 'procedure A;' + #13#10 + 'implementation' + #13#10 +
    'procedure B; begin end;' + #13#10 + 'procedure A; begin B; end;' + #13#10 + 'end.' + #13#10;

procedure ExecOn(const pDb, pSql: string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL(pSql);
    C.Close;
  finally
    C.Free;
  end;
end;

function CountOf(const pDb, pSql: string): Integer;
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    var Q: TFDQuery:= TFDQuery.Create(nil);
    try
      Q.Connection:= C;
      Q.Open(pSql);
      Result:= Q.Fields[0].AsInteger;
    finally
      Q.Free;
    end;
    C.Close;
  finally
    C.Free;
  end;
end;

procedure TDLV250indexdiffkind25EdgeKindTest.SetupFixture;
begin
  FDir:= TDLTemp.NewTestDir('V250idk', 'edgekind');
  var Src: string:= TPath.Combine(FDir, 'src');
  TDirectory.CreateDirectory(Src);
  TFile.WriteAllText(TPath.Combine(Src, 'U.pas'), UNIT_TEXT, TEncoding.ASCII);
  var R: TDLRunResult:= TDLEngine.Run(['index', Src, '--db', TPath.Combine(FDir, 'a.sqlite')]);
  Assert.AreEqual(0, R.ExitCode, 'fixture index: ' + R.Both);
  Assert.IsTrue(CountOf(TPath.Combine(FDir, 'a.sqlite'), 'SELECT count(*) FROM call_edges') > 0, 'fixture has a call edge');
end;

function TDLV250indexdiffkind25EdgeKindTest.DiffCode(const pA, pB: string; out pText: string): Integer;
begin
  var R: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tools\measure\index_db_diff.ps1'), pA, pB]);
  pText:= R.Both;
  Result:= R.ExitCode;
end;

procedure TDLV250indexdiffkind25EdgeKindTest.IdenticalDatabasesAreIdentical;
begin
  var B: string:= TPath.Combine(FDir, 'same.sqlite');
  TFile.Copy(TPath.Combine(FDir, 'a.sqlite'), B, True);
  var Text: string;
  Assert.AreEqual(0, DiffCode(TPath.Combine(FDir, 'a.sqlite'), B, Text), 'exit; ' + Text);
  Assert.IsTrue(Text.Contains('IDENTICAL'), Text);
end;

procedure TDLV250indexdiffkind25EdgeKindTest.EdgeKindOnlyChangeIsReported;
begin
  var B: string:= TPath.Combine(FDir, 'kind.sqlite');
  TFile.Copy(TPath.Combine(FDir, 'a.sqlite'), B, True);
  ExecOn(B, 'UPDATE call_edges SET edge_kind = ''address''');
  Assert.AreEqual(0, CountOf(B, 'SELECT count(*) FROM call_edges WHERE edge_kind IS NOT ''address'''), 'CONTROL: every edge changed');
  var Text: string;
  Assert.AreEqual(1, DiffCode(TPath.Combine(FDir, 'a.sqlite'), B, Text), 'exit; ' + Text);
  Assert.IsTrue(Text.Contains('call_edges') and Text.Contains('DIFF'), 'table named; ' + Text);
  Assert.IsTrue(Text.Contains('[edge_kind]'), 'per-column line names edge_kind; ' + Text);
end;

procedure TDLV250indexdiffkind25EdgeKindTest.UncoveredColumnStopsTheTool;
begin
  var A: string:= TPath.Combine(FDir, 'ctlA.sqlite');
  var B: string:= TPath.Combine(FDir, 'ctlB.sqlite');
  TFile.Copy(TPath.Combine(FDir, 'a.sqlite'), A, True);
  TFile.Copy(TPath.Combine(FDir, 'a.sqlite'), B, True);
  ExecOn(A, 'ALTER TABLE call_edges ADD COLUMN zz_ctl INTEGER');
  ExecOn(B, 'ALTER TABLE call_edges ADD COLUMN zz_ctl INTEGER');
  var Text: string;
  Assert.AreEqual(2, DiffCode(A, B, Text), 'exit; ' + Text);
  Assert.IsTrue(Text.Contains('call_edges.zz_ctl'), Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250indexdiffkind25EdgeKindTest);
end.
