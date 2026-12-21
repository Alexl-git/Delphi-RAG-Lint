unit DLT.V220cyctag.Listing;

/// <summary>2.2 CYCTAG (owner decision 2026-12-21): plain `cycles` lists the groups made only of conditional library
/// copies under their own heading, after the project cycles, counts them separately in the summary line and marks
/// them copy_only in --json; a project with no such group prints exactly what it printed before.</summary>
/// <remarks>Engine run on a scratch index: two project cycles' worth of units (PA, PB) and a second pair (IdA, IdB)
/// that the test writes into project_copies, the way a library re-index leaves them. The no-copy control indexes the
/// same files without the project_copies rows.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The listing, the JSON and the verify side agree on what a copy-only group is.</summary>
  [TestFixture]
  [Category('v220cyctag')]
  TDLV220CycTagListingTest = class
  strict private
    FFx: TC4Fx;
    FPlain: TC4Fx;
  public
    /// <summary>Builds the two indexes (with and without copy rows).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees both work folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Positive: the copy-only group sits under the heading, after the project group.</summary>
    [Test] procedure P1_CopyGroupUnderHeadingAfterProjectGroup;
    /// <summary>Positive: the summary line counts the two kinds separately.</summary>
    [Test] procedure P2_SummaryCountsSeparately;
    /// <summary>Positive: --json marks the copy-only group copy_only = true.</summary>
    [Test] procedure P3_JsonTagsCopyGroup;
    /// <summary>Negative: the project group is listed above the heading and is not tagged in --json.</summary>
    [Test] procedure N1_ProjectGroupNotTagged;
    /// <summary>Negative: no copy rows = the old listing (count line, no heading) and no copy_only key.</summary>
    [Test] procedure N2_NoCopiesOutputUnchanged;
    /// <summary>The pure helpers: a mixed group is not copy-only; the count line without copies is the old line.</summary>
    [Test] procedure U1_Helpers;
    /// <summary>The verify side drops the new heading and count line with the copy groups.</summary>
    [Test] procedure V1_VerifyBesideTaggedListing;
    /// <summary>Positive: --plan tags the copy-only group's heading and counts the two kinds apart.</summary>
    [Test] procedure PL1_PlanTagsCopyGroup;
    /// <summary>Negative: --plan leaves the project group's heading untagged; no copy rows = no tag and no count line.</summary>
    [Test] procedure PL2_PlanProjectAndNoCopiesUnchanged;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DRagLint.Report.CyclePlan,
  DRagLint.CLI.CycleFix,
  DLT.T2h1.FlowRows;

const
  CGroups = 3;
  CPA    = 'unit PA;'#10'interface'#10'implementation'#10'uses PB;'#10'end.'#10;
  CPB    = 'unit PB;'#10'interface'#10'implementation'#10'uses PA;'#10'end.'#10;
  CIdA   = 'unit IdA;'#10'interface'#10'implementation'#10'uses IdB;'#10'end.'#10;
  CIdB   = 'unit IdB;'#10'interface'#10'implementation'#10'uses IdA;'#10'end.'#10;
  CDpr   = 'program Demo;'#10#10'uses'#10'  PA in ''PA.pas'','#10'  PB in ''PB.pas'','#10'  IdA in ''IdA.pas'','#10 +
           '  IdB in ''IdB.pas'';'#10#10'begin'#10'end.'#10;
  CDproj = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
           '  <PropertyGroup><MainSource>Demo.dpr</MainSource></PropertyGroup>'#10 +
           '  <ItemGroup>'#10'    <DelphiCompile Include="Demo.dpr"><MainSource>MainSource</MainSource></DelphiCompile>'#10 +
           '    <DCCReference Include="PA.pas"/>'#10'    <DCCReference Include="PB.pas"/>'#10 +
           '    <DCCReference Include="IdA.pas"/>'#10'    <DCCReference Include="IdB.pas"/>'#10'  </ItemGroup>'#10'</Project>'#10;
  CMarkCopies =
    'INSERT INTO project_copies (file_id, library_db, library_fp, symbols, copied_at_unix) ' +
    'SELECT id, ''lib.sqlite'', ''fp'', '''', 0 FROM files WHERE lower(path) LIKE ''%ida.pas'' OR lower(path) LIKE ''%idb.pas''';

function NewFx(const pTag: string; pWithCopies: Boolean): TC4Fx;
begin
  Result:= TC4Fx.Create(pTag);
  Result.Put('PA.pas', CPA);
  Result.Put('PB.pas', CPB);
  Result.Put('IdA.pas', CIdA);
  Result.Put('IdB.pas', CIdB);
  Result.Put('Demo.dpr', CDpr);
  Result.Put('Demo.dproj', CDproj);
  var Idx: TC4Res:= Result.IndexProject(Result.P('Demo.dproj'));
  Assert.AreEqual(0, Idx.Code, Idx.Out);
  if pWithCopies then Assert.AreEqual('ok', TT2hFlowRows.Exec(Result.Db, [CMarkCopies]));
end;

function Cycles(pFx: TC4Fx; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['cycles', '--db', pFx.Db];
  for var A: string in pExtra do Args:= Args + [A];
  pFx.OutOnly:= True;
  var R: TC4Res:= pFx.Run(Args);
  Assert.AreEqual(0, R.Code, R.Out);
  Result:= R.Out;
end;

procedure TDLV220CycTagListingTest.SetupFixture;
begin
  FFx   := NewFx('v220-cyctag', True);
  FPlain:= NewFx('v220-cyctag-plain', False);
end;

procedure TDLV220CycTagListingTest.TearDownFixture;
begin
  FPlain.Free;
  FFx.Free;
end;

procedure TDLV220CycTagListingTest.P1_CopyGroupUnderHeadingAfterProjectGroup;
begin
  var T: string:= Cycles(FFx, []);
  var Head: Integer:= T.IndexOf(CCycleCopyHeading);
  Assert.IsTrue(Head > 0, 'the heading must be printed' + #10 + T);
  Assert.IsTrue(T.IndexOf('ida') > Head, 'the copy group is listed under the heading' + #10 + T);
  Assert.IsTrue((T.IndexOf('pa <->') >= 0) and (T.IndexOf('pa <->') < Head), 'the project group is listed before it' + #10 + T);
end;

procedure TDLV220CycTagListingTest.P2_SummaryCountsSeparately;
begin
  Assert.Contains(Cycles(FFx, []), CycleCountLine(1, 1));
end;

procedure TDLV220CycTagListingTest.P3_JsonTagsCopyGroup;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Cycles(FFx, ['--format', 'json']));
  try
    var Found: Boolean:= False;
    for var G: TJSONValue in V as TJSONArray do
      if (G.ToJSON.IndexOf('IdA') >= 0) or (G.ToJSON.IndexOf('ida') >= 0) then
      begin
        Found:= True;
        Assert.IsNotNull((G as TJSONObject).GetValue('copy_only'), 'the copy group must carry copy_only');
        Assert.AreEqual('true', (G as TJSONObject).GetValue('copy_only').ToJSON);
      end;
    Assert.IsTrue(Found, 'the copy group must be in the JSON');
  finally
    V.Free;
  end;
end;

procedure TDLV220CycTagListingTest.N1_ProjectGroupNotTagged;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Cycles(FFx, ['--format', 'json']));
  try
    var Seen: Integer:= 0;
    for var G: TJSONValue in V as TJSONArray do
      if (G.ToJSON.ToLower.IndexOf('"pa"') >= 0) then
      begin
        Inc(Seen);
        Assert.IsNull((G as TJSONObject).GetValue('copy_only'), 'a project cycle is not tagged');
      end;
    Assert.AreEqual(1, Seen, 'the project group must be in the JSON');
  finally
    V.Free;
  end;
end;

procedure TDLV220CycTagListingTest.N2_NoCopiesOutputUnchanged;
begin
  var T: string:= Cycles(FPlain, []);
  Assert.Contains(T, CycleCountLine(2, 0));
  Assert.DoesNotContain(T, CCycleCopyHeading);
  Assert.DoesNotContain(Cycles(FPlain, ['--format', 'json']), 'copy_only');
end;

procedure TDLV220CycTagListingTest.U1_Helpers;
begin
  Assert.IsTrue(IsCopyOnlyGroup(['ida', 'idb'], ['IdA', 'IdB']));
  Assert.IsFalse(IsCopyOnlyGroup(['ida', 'pa'], ['IdA', 'IdB']), 'a group with one project unit is not copy-only');
  Assert.IsFalse(IsCopyOnlyGroup(['ida', 'idb'], []), 'no copies = no copy-only group');
  Assert.AreEqual(Format(CCycleCountFmt, [CGroups]), CycleCountLine(CGroups, 0));
end;

procedure TDLV220CycTagListingTest.V1_VerifyBesideTaggedListing;
begin
  var Actual: string:= Cycles(FFx, []);
  var Predicted: string:= Format(CCycleCountFmt, [1]) + #10 + Format(CCycleGroupFmt, [2, 'pa <-> pb', CCycleTagImplOnly]) +
    #10 + CCycleEdgesHint;
  Assert.IsTrue(SameCyclesOutputBesideCopies(Predicted, Actual, ['IdA', 'IdB']), Actual);
end;

function Plan(pFx: TC4Fx): string;
begin
  Result:= Cycles(pFx, ['--plan', '--library-db', 'none']);
end;

procedure TDLV220CycTagListingTest.PL1_PlanTagsCopyGroup;
begin
  var T: string:= Plan(FFx);
  Assert.Contains(T, PlanCountLine(1, 1), 'the plan counts the kinds apart');
  var Heads: TArray<string>:= [];
  for var L: string in T.Split([#10]) do
    if L.StartsWith('## Cycle ') then Heads:= Heads + [L.TrimRight([#13])];
  Assert.IsTrue(Length(Heads) = 2, T);
  for var H: string in Heads do
    Assert.IsTrue(H.ToLower.Contains('ida') = H.EndsWith(CCyclePlanCopyTag), 'only the copy group is tagged: ' + H);
end;

procedure TDLV220CycTagListingTest.PL2_PlanProjectAndNoCopiesUnchanged;
begin
  var T: string:= Plan(FPlain);
  Assert.DoesNotContain(T, CCyclePlanCopyTag);
  Assert.DoesNotContain(T, 'library-copy');
  Assert.AreEqual('', PlanCountLine(2, 0), 'no copies = no extra line');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220CycTagListingTest);

end.
