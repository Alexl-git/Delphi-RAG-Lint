unit DLT.Dlbattery.Inputs;

/// <summary>Tests of DLB.Inputs (BATTERYPREREQ25): the battery-inputs.tsv prerequisite / input check and the shard-caps.tsv per-shard caps.</summary>
/// <remarks>Each check has a positive control (the same call on a complete input is clean) so a check that can never fail cannot pass.
/// Manifests are planted as text under a scratch folder; the two shipped files are parsed for the rows the lane promises.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Prerequisite and input checks.</summary>
  [TestFixture]
  [Category('dlbattery')]
  TInputsTests = class
  public
    /// <summary>Comment, blank and short lines are ignored; kinds and columns are read.</summary>
    [Test] procedure ParseReadsRows;
    /// <summary>Missing prerequisites come back as ONE list; control: with the files present the list is empty.</summary>
    [Test] procedure MissingPrereqsListedTogether;
    /// <summary>A row only applies when a selected runner matches its scope; control: a matching runner makes it apply.</summary>
    [Test] procedure ScopeLimitsRows;
    /// <summary>A missing input is reported; control: present on disk -> ExportEnv sets its var and it is no longer missing.</summary>
    [Test] procedure MissingInputReportedAndExported;
    /// <summary>An input path that is not absolute is looked for below the repo. Control: an absolute one is not.</summary>
    [Test] procedure RelativeInputIsBelowTheRepo;
    /// <summary>A SKIP reason naming an input's marker is classified; an unrelated one is not.</summary>
    [Test] procedure SkipForMissingInputClassified;
    /// <summary>A named shard gets max(requested, file); an unnamed shard keeps the request; control: no file text = request.</summary>
    [Test] procedure ShardCapOnlyForNamedShards;
    /// <summary>The shipped manifest names the helper exes and the four optional inputs; the shipped caps name parity and t5as5.</summary>
    [Test] procedure ShippedFilesCarryPromisedRows;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLB.Inputs,
  DLT.Paths,
  DLT.Temp;

const
  TAB = #9;
  DLTESTER_RUNNER = 'tests/dltester/DLTester1.exe';

function ScratchDir(const pName: string): string;
begin
  Result:= TDLTemp.NewTestDir('Dlbattery', pName);
end;

function Cnt(const pRows: TArray<TDLBInputRow>): Integer;
begin
  Result:= Length(pRows);
end;

function Row(const pKind, pName, pEnv, pPath, pMarker, pScope: string): string;
begin
  Result:= string.Join(TAB, [pKind, pName, pEnv, pPath, 'provider of ' + pName, pMarker, pScope]) + sLineBreak;
end;

procedure TInputsTests.ParseReadsRows;
begin
  var Rows: TArray<TDLBInputRow>:= TDLBInputs.Parse('# comment' + sLineBreak + sLineBreak + 'prereq' + TAB + 'short' + sLineBreak +
    Row('prereq', 'a.exe', '-', 'x\a.exe', '-', DLTESTER_RUNNER) + Row('input', 'data', 'DL_X', 'D:\d', 'DLX', DLTESTER_RUNNER));
  Assert.AreEqual(2, Cnt(Rows), 'comment, blank and short lines are not rows');
  Assert.IsTrue(Rows[0].Kind = ikPrereq);
  Assert.AreEqual('', Rows[0].Env, '- means none');
  Assert.IsTrue(Rows[1].Kind = ikInput);
  Assert.AreEqual('DL_X', Rows[1].Env);
  Assert.AreEqual('DLX', Rows[1].Marker);
end;

procedure TInputsTests.MissingPrereqsListedTogether;
begin
  var Repo: string:= ScratchDir('inp1');
  try
    var Rows: TArray<TDLBInputRow>:= TDLBInputs.Parse(Row('prereq', 'one.exe', '-', 'b\one.exe', '-', '-') +
      Row('prereq', 'two.exe', '-', 'b\two.exe', '-', '-') + Row('prereq', 'three.exe', '-', 'b\three.exe', '-', '-'));
    TDirectory.CreateDirectory(TPath.Combine(Repo, 'b'));
    TFile.WriteAllText(TPath.Combine(Repo, 'b\two.exe'), 'x');
    var M: TArray<TDLBInputRow>:= TDLBInputs.Missing(Rows, ikPrereq, Repo, [DLTESTER_RUNNER]);
    Assert.AreEqual(2, Cnt(M), 'one list with BOTH absent exes');
    Assert.AreEqual('one.exe', M[0].Name);
    Assert.AreEqual('three.exe', M[1].Name);
    TFile.WriteAllText(TPath.Combine(Repo, 'b\one.exe'), 'x');
    TFile.WriteAllText(TPath.Combine(Repo, 'b\three.exe'), 'x');
    Assert.AreEqual(0, Cnt(TDLBInputs.Missing(Rows, ikPrereq, Repo, [DLTESTER_RUNNER])), 'control: all present -> nothing missing');
  finally
    TDirectory.Delete(Repo, True);
  end;
end;

procedure TInputsTests.ScopeLimitsRows;
begin
  var Rows: TArray<TDLBInputRow>:= TDLBInputs.Parse(Row('prereq', 'only-dltester', '-', 'nope.exe', '-', DLTESTER_RUNNER));
  Assert.IsFalse(TDLBInputs.Applies(Rows[0], ['tests/autodoc/run_doc_cap.ps1']), 'a narrowed run without the DLTester runner needs nothing');
  Assert.IsTrue(TDLBInputs.Applies(Rows[0], ['tests/autodoc/run_doc_cap.ps1', DLTESTER_RUNNER]), 'control: the DLTester runner selected');
  Assert.AreEqual(0, Cnt(TDLBInputs.Missing(Rows, ikPrereq, 'C:\nonexistent-repo', ['tests/autodoc/run_doc_cap.ps1'])));
  Assert.AreEqual(1, Cnt(TDLBInputs.Missing(Rows, ikPrereq, 'C:\nonexistent-repo', [DLTESTER_RUNNER])));
end;

procedure TInputsTests.MissingInputReportedAndExported;
begin
  var Dir: string:= ScratchDir('inp2');
  var VarName: string:= Format('DL_BATTERYPREREQ25_T%d', [GetCurrentProcessId]);
  try
    var Data: string:= TPath.Combine(Dir, 'data.bin');
    var Rows: TArray<TDLBInputRow>:= TDLBInputs.Parse(Row('input', 'data', VarName, Data, VarName, DLTESTER_RUNNER));
    Assert.AreEqual(1, Cnt(TDLBInputs.Missing(Rows, ikInput, Dir, [DLTESTER_RUNNER])), 'absent input is reported');
    Assert.AreEqual(0, TDLBInputs.ExportEnv(Rows, Dir), 'nothing to export while absent');
    TFile.WriteAllText(Data, 'x');
    Assert.AreEqual(1, TDLBInputs.ExportEnv(Rows, Dir), 'control: present -> the env var is set');
    Assert.AreEqual(Data, GetEnvironmentVariable(VarName));
    Assert.AreEqual(0, Cnt(TDLBInputs.Missing(Rows, ikInput, Dir, [DLTESTER_RUNNER])), 'control: present input is not missing');
  finally
    SetEnvironmentVariable(PChar(VarName), nil);
    TDirectory.Delete(Dir, True);
  end;
end;

procedure TInputsTests.RelativeInputIsBelowTheRepo;
begin
  var Rows: TArray<TDLBInputRow>:= TDLBInputs.Parse(Row('input', 'tool', '-', 'tests\x\tool.exe', 'tool.exe is not built', '-') + Row('input', 'data', '-', 'D:\d', '-', '-'));
  Assert.AreEqual('C:\repo\tests\x\tool.exe', TDLBInputs.Resolve(Rows[0], 'C:\repo'));
  Assert.AreEqual('D:\d', TDLBInputs.Resolve(Rows[1], 'C:\repo'), 'control');
end;

procedure TInputsTests.SkipForMissingInputClassified;
begin
  var Rows: TArray<TDLBInputRow>:= TDLBInputs.Parse(Row('input', 'Loader2019 copy', 'DL_PS2507_CYC_LOADER', 'D:\l', 'DL_PS2507_CYC_LOADER', '-'));
  Assert.AreEqual('Loader2019 copy', TDLBInputs.SkipInput(Rows, 'TCycLoaderGate.Gate  DL_PS2507_CYC_LOADER not set'));
  Assert.AreEqual('', TDLBInputs.SkipInput(Rows, 'TLspProxy.N14  LspStubServer.exe not built'), 'control: another skip is not an input skip');
end;

procedure TInputsTests.ShardCapOnlyForNamedShards;
begin
  var Caps: string:= '# c' + sLineBreak + 'parity' + TAB + '30' + TAB + 'why' + sLineBreak;
  Assert.AreEqual(30, TDLBInputs.ShardCapMin(Caps, 'parity', 15), 'named shard is lifted from the 15 min request');
  Assert.AreEqual(15, TDLBInputs.ShardCapMin(Caps, 'lint', 15), 'an unnamed shard keeps the request: no blanket raise');
  const LARGER_MIN: Integer = 45;
  Assert.AreEqual(LARGER_MIN, TDLBInputs.ShardCapMin(Caps, 'parity', LARGER_MIN), 'a larger request is never lowered');
  Assert.AreEqual(15, TDLBInputs.ShardCapMin('', 'parity', 15), 'control: no caps text, no change');
end;

procedure TInputsTests.ShippedFilesCarryPromisedRows;
begin
  var Repo: string:= TDLPaths.RepoRoot;
  var Dir: string:= TPath.Combine(Repo, 'tests\dltester\battery');
  var Rows: TArray<TDLBInputRow>:= TDLBInputs.Parse(TFile.ReadAllText(TPath.Combine(Dir, 'battery-inputs.tsv')));
  var NameList: TArray<string>:= nil;
  var Markers: Integer:= 0;
  for var R: TDLBInputRow in Rows do
  begin
    NameList:= NameList + [R.Name];
    if (R.Kind = ikInput) and (R.Marker <> '') and (R.Env <> '') then Inc(Markers);
  end;
  var Names: string:= '|' + string.Join('|', NameList) + '|';
  for var N: string in ['LspStubServer.exe', 'drag-lint-switch.exe', 'stub-engine.exe'] do
    Assert.IsTrue(Names.Contains('|' + N + '|'), 'prereq row ' + N);
  Assert.AreEqual('GlyphDecodeCheck.exe (needs DevExpress)', TDLBInputs.SkipInput(Rows, 'SKIP: GlyphDecodeCheck.exe is not built (tests\battery.bat prepare)'), 'the skipped glyph checks are named');
  Assert.AreEqual('preprocessor oracle (tree-sitter-delphi13)', TDLBInputs.SkipInput(Rows, 'SKIP: preprocessor oracle not here -- not compared: node.exe not found'), 'the skipped comparisons with the oracle are named');
  Assert.AreEqual(4, Markers, 'four optional inputs with env + marker (Loader2019, old tree-sitter-dfm.dll, CLIENT-Micronite2027, the oracle)');
  var Caps: string:= TFile.ReadAllText(TPath.Combine(Dir, 'shard-caps.tsv'));
  Assert.AreEqual(30, TDLBInputs.ShardCapMin(Caps, 'parity', 15));
  Assert.AreEqual(30, TDLBInputs.ShardCapMin(Caps, 't5as5', 15));
  Assert.AreEqual(15, TDLBInputs.ShardCapMin(Caps, 'callresolve', 15));
end;

initialization
  TDUnitX.RegisterTestFixture(TInputsTests);

end.
