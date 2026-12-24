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
    /// <summary>A files row that differs is re-read and its column named (the query carries a sub-select with its own WHERE).</summary>
    [Test] procedure FilesRowChangeIsReported;
    /// <summary>The sample rows of a changed symbol are those of its own file, not of the whole table.</summary>
    [Test] procedure SymbolSamplesStayInTheirFile;
    /// <summary>INT25: files.size is stored as -size-1 when the file was read in the second it was written; that sign is a
    /// clock race, not a difference. Control: another real size is reported.</summary>
    [Test] procedure RacySizeSignIsNotADifference;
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
  UNIT2_TEXT = 'unit V;' + #13#10 + 'interface' + #13#10 + 'procedure Z;' + #13#10 + 'implementation' + #13#10 +
    'procedure Z; begin end;' + #13#10 + 'end.' + #13#10;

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
  TFile.WriteAllText(TPath.Combine(Src, 'V.pas'), UNIT2_TEXT, TEncoding.ASCII);
  var R: TDLRunResult:= TDLEngine.Run(['index', Src, '--db', TPath.Combine(FDir, 'a.sqlite')]);
  Assert.AreEqual(0, R.ExitCode, 'fixture index: ' + R.Both);
  Assert.IsTrue(CountOf(TPath.Combine(FDir, 'a.sqlite'), 'SELECT count(*) FROM call_edges') > 0, 'fixture has a call edge');
end;

function TDLV250indexdiffkind25EdgeKindTest.DiffCode(const pA, pB: string; out pText: string): Integer;  // dl:ok method-could-be-static@dc91 -- REVIEWED 2026-12-23 INT25: a helper of this one fixture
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

procedure TDLV250indexdiffkind25EdgeKindTest.FilesRowChangeIsReported;
begin
  var B: string:= TPath.Combine(FDir, 'files.sqlite');
  TFile.Copy(TPath.Combine(FDir, 'a.sqlite'), B, True);
  ExecOn(B, 'UPDATE files SET framework = ''zz'' WHERE lower(path) LIKE ''%u.pas''');  // dl:ok sql-like-leading-wildcard@eb49 -- REVIEWED 2026-12-23 INT25: two-row fixture table
  var Text: string;
  Assert.AreEqual(1, DiffCode(TPath.Combine(FDir, 'a.sqlite'), B, Text), 'exit; ' + Text);
  Assert.IsTrue(Text.Contains('[framework]'), 'per-column line names framework; ' + Text);
  Assert.IsFalse(Text.Contains('syntax error'), Text);
end;

procedure TDLV250indexdiffkind25EdgeKindTest.SymbolSamplesStayInTheirFile;
begin
  var B: string:= TPath.Combine(FDir, 'syms.sqlite');
  TFile.Copy(TPath.Combine(FDir, 'a.sqlite'), B, True);
  ExecOn(B, 'UPDATE symbols SET modifiers = ''zz'' WHERE name IN (''A'', ''Z'')');
  Assert.AreEqual(2, CountOf(B, 'SELECT count(*) FROM symbols WHERE modifiers = ''zz'''), 'CONTROL: one changed symbol per file');
  var Text: string;
  Assert.AreEqual(1, DiffCode(TPath.Combine(FDir, 'a.sqlite'), B, Text), 'exit; ' + Text);
  Assert.IsTrue(Text.Contains('u.pas: only A 1, only B 1'), 'u.pas counts its own row; ' + Text);
  Assert.IsTrue(Text.Contains('v.pas: only A 1, only B 1'), 'v.pas counts its own row; ' + Text);
end;

procedure TDLV250indexdiffkind25EdgeKindTest.RacySizeSignIsNotADifference;
begin
  var A: string:= TPath.Combine(FDir, 'size_a.sqlite');
  var B: string:= TPath.Combine(FDir, 'size_b.sqlite');
  TFile.Copy(TPath.Combine(FDir, 'a.sqlite'), A, True);
  TFile.Copy(A, B, True);
  ExecOn(A, 'UPDATE files SET size = 100');
  ExecOn(B, 'UPDATE files SET size = -101');
  var Text: string;
  Assert.AreEqual(0, DiffCode(A, B, Text), 'settled 100 = unsettled -101; ' + Text);
  ExecOn(B, 'UPDATE files SET size = -102');
  Assert.AreEqual(1, DiffCode(A, B, Text), 'CONTROL: 100 <> 101; ' + Text);
  Assert.IsTrue(Text.Contains('[size]'), 'per-column line names size; ' + Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250indexdiffkind25EdgeKindTest);
end.
