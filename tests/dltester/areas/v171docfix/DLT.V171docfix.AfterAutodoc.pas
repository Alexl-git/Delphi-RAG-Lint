unit DLT.V171docfix.AfterAutodoc;

/// <summary>An autodoc round (`document-all --apply`, then a reindex) changes no unused-global / unused-public-symbol
/// verdict, and a second round proposes no edits.</summary>
/// <remarks>The recorded shape of the round-1 autodoc report (findings 338 -> 8 after one round): the unused
/// const and routine live in a unit that two projects list, and the docs the round writes name them. Right after
/// the round only P1 is reindexed, so P2's index is stale: the findings are withheld and the run SAYS so. With P2
/// reindexed too, the same findings are back. Spawned engine, scratch databases, scratch manifest. Category
/// v171docfix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Lint before and after one autodoc round over a unit shared by two projects.</summary>
  [TestFixture]
  [Category('v171docfix')]
  TDLV171docfixAfterAutodocTest = class
  strict private
    FBefore: string;
    FSibStale: string;
    FAfter: string;
    FShared: string;
    FEditsA: string;
    FEditsB: string;
  public
    /// <summary>Indexes both projects, lints, documents, reindexes P1, lints, reindexes P2, lints, documents again.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Control: before the round the dead const, var and routine are reported.</summary>
    [Test] procedure ReportedBeforeAutodoc;
    /// <summary>Control: the round wrote edits, and a /// line it wrote names the dead const and routine.</summary>
    [Test] procedure AutodocNamesTheDeadSymbols;
    /// <summary>Only P1 reindexed: no finding can be proved, and the run says it withheld the checks.</summary>
    [Test] procedure StaleSiblingIsSaid;
    /// <summary>GATE: both reindexed: the same symbols are reported as before the round.</summary>
    [Test] procedure ReportedAfterAutodoc;
    /// <summary>Control: the const, routine and var that code uses are silent before and after.</summary>
    [Test] procedure UsedSymbolsStaySilent;
    /// <summary>GATE: the second `document-all` proposes 0 edits.</summary>
    [Test] procedure SecondDocumentNoEdits;
  end;

implementation

uses
  System.SysUtils,
  DLT.Doc1.Util,
  DLT.Paths,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4e5.Common;

const
  CDead: array[0..2] of string = ('MachineEpsilon', 'GDeadCounter', 'UTF8CEncode');
  CUsed: array[0..2] of string = ('CLiveLimit', 'GLiveCounter', 'ScaleValue');
  CProjects: array[0..1] of string = ('P1', 'P2');

{ One project that lists the shared unit and its own main unit. }
procedure WriteProject(pFx: TC4Fx; const pName: string);
begin
  var Main: string:= pName + 'Main';
  pFx.Put(pName + '\' + pName + '.dpr', TT5.L(['program ' + pName + ';', '', 'uses', '  SharedMath in ''..\shared\SharedMath.pas'',',
    '  ' + Main + ' in ''' + Main + '.pas'';', '', 'begin', '  Run' + pName + ';', 'end.']));
  pFx.Put(pName + '\' + pName + '.dproj', TT5.L(['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">',
    '  <PropertyGroup><MainSource>' + pName + '.dpr</MainSource></PropertyGroup>', '  <ItemGroup>',
    '    <DelphiCompile Include="' + pName + '.dpr"><MainSource>MainSource</MainSource></DelphiCompile>',
    '    <DCCReference Include="..\shared\SharedMath.pas"/>', '    <DCCReference Include="' + Main + '.pas"/>', '  </ItemGroup>', '</Project>']));
  pFx.Put(pName + '\' + Main + '.pas', TT5.L(['unit ' + Main + ';', '', 'interface', '', 'procedure Run' + pName + ';', '',
    'implementation', '', 'uses', '  SharedMath;', '', 'procedure Run' + pName + ';', 'begin', '  GLiveCounter:= ScaleValue(CLiveLimit);', 'end;', '', 'end.']));
end;

procedure WriteShared(pFx: TC4Fx);
begin
  pFx.Put('shared\SharedMath.pas', TT5.L(['unit SharedMath;', '', 'interface', '', 'const', '  // Smallest step of the scale.', '  MachineEpsilon = 5E-16;',
    '  CLiveLimit = 10;', '', 'var', '  GLiveCounter: Integer;', '  GDeadCounter: Integer;', '',
    '// Scales a value; MachineEpsilon is the tolerance and UTF8CEncode is not needed, GDeadCounter counts.',
    'function ScaleValue(pValue: Integer): Integer;', '// Encodes a text.', 'function UTF8CEncode(const pText: string): string;', '',
    'implementation', '', 'function ScaleValue(pValue: Integer): Integer;', 'begin', '  Result:= pValue * 2;', 'end;', '',
    'function UTF8CEncode(const pText: string): string;', 'begin', '  Result:= pText;', 'end;', '', 'end.']));
end;

procedure IndexProject(pFx: TC4Fx; const pName: string);
begin
  Assert.AreEqual(0, TT5.Code(pFx, ['index', '--project', pFx.P(pName + '\' + pName + '.dproj'), '--db', pFx.P(pName + '.sqlite'), '--quiet']), 'index ' + pName);
end;

{ The two rules' findings on P1 plus the cross-project notes. }
function LintShared(pFx: TC4Fx): string;
begin
  Result:= '';
  var Text: string:= TT3.Go(pFx, ['lint-all', '--output', pFx.P('lintall.txt'), '--db', pFx.P('P1.sqlite'), '--config', pFx.P('drag-lint.json'),
    '--rules-dir', TDLPaths.Repo('rules'), '--quiet']).Both;
  for var Line: string in TD1.Lines(Text) do
    if C4Rx(Line, 'unused-public-symbol|unused-global|cross-project') then
      Result:= Result + Line + #10;
end;

function DocumentEdits(pFx: TC4Fx; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['document-all', '--db', pFx.P('P1.sqlite'), '--json'];
  for var A: string in pExtra do
    Args:= Args + [A];
  Result:= TD1.JField(TT3.Go(pFx, Args).StdOut, 'edits');
end;

procedure TDLV171docfixAfterAutodocTest.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v171docfix');
  try
    WriteShared(Fx);
    var Sections: string:= '';
    for var P: string in CProjects do
    begin
      WriteProject(Fx, P);
      Sections:= Sections + (if Sections = '' then '' else ', ') + '{ "name": "' + P + '", "include": ["' + Fx.P(P).Replace('\', '\\') + '"] }';
    end;
    Fx.Put('drag-lint.json', TT5.L(['{', '  "settings": { "defaultPlatform": "Win64" },',
      '  "indexes": { "outDir": "' + Fx.Work.Replace('\', '\\') + '", "sections": [' + Sections + '] }', '}']));
    for var P: string in CProjects do
      IndexProject(Fx, P);
    FBefore:= LintShared(Fx);
    FEditsA:= DocumentEdits(Fx, ['--apply', '--no-backup']);
    FShared:= TD1.Get(Fx.P('shared\SharedMath.pas'));
    IndexProject(Fx, 'P1');
    FSibStale:= LintShared(Fx);
    IndexProject(Fx, 'P2');
    FAfter := LintShared(Fx);
    FEditsB:= DocumentEdits(Fx, []);
  finally
    Fx.Free;
  end;
end;

procedure TDLV171docfixAfterAutodocTest.ReportedBeforeAutodoc;
begin
  for var N: string in CDead do
    Assert.IsTrue(C4Rx(FBefore, '\b' + N + '\b'), N + ' before: ' + FBefore);
end;

procedure TDLV171docfixAfterAutodocTest.AutodocNamesTheDeadSymbols;
begin
  Assert.IsTrue(StrToIntDef(FEditsA, 0) > 0, 'pass 1 edits=' + FEditsA);
  for var N: string in CDead do
    Assert.IsTrue(C4Rx(FShared, '///[^\n]*\b' + N + '\b'), N + ' in a /// line: ' + FShared);
end;

procedure TDLV171docfixAfterAutodocTest.StaleSiblingIsSaid;
begin
  Assert.IsTrue(C4Rx(FSibStale, 'note: cross-project: \d+ check\(s\) on units shared with P2 were withheld'), 'stale sibling: ' + FSibStale);
  for var N: string in CDead do
    Assert.IsFalse(C4Rx(FSibStale, '\b' + N + '\b'), N + ' with P2 stale: ' + FSibStale);
end;

procedure TDLV171docfixAfterAutodocTest.ReportedAfterAutodoc;
begin
  for var N: string in CDead do
    Assert.IsTrue(C4Rx(FAfter, '\b' + N + '\b'), N + ' after: ' + FAfter);
  Assert.IsFalse(FAfter.Contains('withheld'), 'nothing withheld: ' + FAfter);
end;

procedure TDLV171docfixAfterAutodocTest.UsedSymbolsStaySilent;
begin
  for var N: string in CUsed do
    Assert.IsFalse(C4Rx(FBefore + FAfter, '\b' + N + '\b'), N + ': ' + FBefore + FAfter);
end;

procedure TDLV171docfixAfterAutodocTest.SecondDocumentNoEdits;
begin
  Assert.AreEqual('0', FEditsB, 'pass 2 edits');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171docfixAfterAutodocTest);

end.