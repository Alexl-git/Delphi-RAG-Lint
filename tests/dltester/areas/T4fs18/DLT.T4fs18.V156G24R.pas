unit DLT.T4fs18.V156G24R;

/// <summary>Twin of run_v156_G24R.ps1: the OFF-by-default rule member-could-be-private also proposes the tighter visibilities (private to strict private, protected to strict private / strict protected, public to protected). Fixture tests\autotest\fixtures\v156-G24R: a line ending in { (+) } must carry a tightening finding, { (-) } must not, the proposed target is the right one, the old finding is unchanged, no member gets two findings, the rule is silent without --rule, a copy without the descendant unit loses the descendant-only findings, and the existing 1.52 findings (fixture v152-ATLB markers, in-process; the retired run_v152_ATLB.ps1 runner is covered fully by DLT.T4cs6.Atlb) still hold.</summary>
/// <remarks>32 checks as the runner (the fires / silent marker loops expanded: 5 + 14 lines of the fixture; ids carry the line number, the volatile "(got: ...)" list is in the failure detail). The engines run with the repo root as cwd, as the runner does (Set-Location). The last check no longer spawns powershell (2.2 PSF22F2): it re-checks the v152-ATLB markers in-process. Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_G24R.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18V156G24RTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Assert of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S18G24RCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs18.H3Common;

const
  RuleName = 'member-could-be-private';
  TightPattern = 'strict private|strict protected|could be protected';
  FiresId = 'UTight.pas: tightening fires at line ';
  SilentId = 'UTight.pas: tightening silent at line ';

type
  TFind = record
    Rule: string;
    FileName: string;
    Msg: string;
    Line: Integer;
  end;

function Findings(pFx: TC4Fx; const pExe: string; const pArgs: array of string): TArray<TFind>;
begin
  Result:= nil;
  var R: TDLProcResult:= TH3.Go(pFx, pExe, pArgs);
  if R.StdOut.Trim = '' then
    Exit;
  var J: TJSONValue:= TH3.ParseJson(R.StdOut);
  try
    var Items: TArray<TJSONValue>:= nil;
    if J is TJSONArray then
      for var E: TJSONValue in TJSONArray(J) do
        Items:= Items + [E]
    else if J is TJSONObject then
      Items:= [J];
    for var E: TJSONValue in Items do
    begin
      var F: TFind;
      F.Rule:= TH3.StrOf(TH3.Get(E, 'rule'));
      F.FileName:= TH3.StrOf(TH3.Get(E, 'file_path'));
      F.Msg:= TH3.StrOf(TH3.Get(E, 'message'));
      F.Line:= TH3.IntOf(TH3.Get(E, 'start_line'), 0);
      Result:= Result + [F];
    end;
  finally
    J.Free;
  end;
end;

function RowsOf(const pFindings: TArray<TFind>; const pFileEnd: string): TArray<TFind>;
begin
  Result:= nil;
  for var F: TFind in pFindings do
    if TH3.Eq(F.Rule, RuleName) and F.FileName.EndsWith(pFileEnd, True) then
      Result:= Result + [F];
end;

function LinesOf(const pRows: TArray<TFind>): TArray<Integer>;
begin
  Result:= nil;
  for var F: TFind in pRows do
    Result:= Result + [F.Line];
end;

function HasLine(const pLines: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in pLines do
    if L = pLine then
      Exit(True);
end;

function JoinInts(const pLines: TArray<Integer>): string;
begin
  Result:= '';
  for var L: Integer in pLines do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
end;

procedure TDLT4fs18V156G24RTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-g24r');
  try
    Fx.Cwd:= TDLPaths.RepoRoot;
    var Exe: string:= TT3.Exe;
    Fx.CopyFixture('tests\autotest\fixtures\v156-G24R', 'src');
    var Src: string:= Fx.P('src');
    var Tight: string:= TPath.Combine(Src, 'UTight.pas');
    var DbA: string:= Fx.P('a.sqlite');

    var Ix: TDLProcResult:= TH3.Index(Fx, Exe, Src, DbA);
    FRec.Add('fixture folder indexed (exit *)', (Ix.ExitCode = 0) and TFile.Exists(DbA), 'exit ' + IntToStr(Ix.ExitCode));
    Fx.Put('cfg.json', '{"params":{"member-could-be-private":{"suggest-strict":true}}}');  // MEMBERPRIV23: the strict forms (G-24) are opt-in
    var F: TArray<TFind>:= Findings(Fx, Exe, ['lint-all', '--db', TT4fDb.Guard(DbA), '--config', Fx.P('cfg.json'), '--rule', RuleName, '--json']);
    var Rows: TArray<TFind>:= RowsOf(F, 'UTight.pas');
    var TightRows: TArray<TFind>:= nil;
    var TightLines: TArray<Integer>:= nil;
    for var R: TFind in Rows do
      if TH3.Rx(R.Msg, TightPattern) then
      begin
        TightRows:= TightRows + [R];
        TightLines:= TightLines + [R.Line];
      end;

    // markers of the fixture copy: { (+) } and { (-) } at the end of a line
    var All: TArray<string>:= TFile.ReadAllLines(Tight);
    var Plus: TArray<Integer>:= nil;
    var Minus: TArray<Integer>:= nil;
    for var I: Integer:= 0 to High(All) do
    begin
      if TH3.Rx(All[I], '\{ \(\+\) \}\s*$') then
        Plus:= Plus + [I + 1]
      else if TH3.Rx(All[I], '\{ \(-\) \}\s*$') then
        Minus:= Minus + [I + 1];
    end;
    var Got: string:= JoinInts(TightLines);
    for var L: Integer in Plus do
      FRec.Add(FiresId + IntToStr(L), HasLine(TightLines, L), 'got: ' + Got);
    for var L: Integer in Minus do
      FRec.Add(SilentId + IntToStr(L), not HasLine(TightLines, L), 'got: ' + Got);

    // the proposed target is the right one
    var LineOf: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
    try
      for var I: Integer:= 0 to High(All) do
      begin
        var M: TMatch:= TRegEx.Match(All[I], '^\s+(?:procedure )?(\w+)[:;].*\{ \(\+\) \}');
        if M.Success then
          LineOf.AddOrSetValue(LowerCase(M.Groups[1].Value), I + 1);
      end;
      var LineFor: TFunc<string, Integer>:= function(pName: string): Integer
        begin
          if not LineOf.TryGetValue(LowerCase(pName), Result) then
            Result:= -1;
        end;
      var MsgAt: TFunc<Integer, string>:= function(pLine: Integer): string
        begin
          Result:= H3_NULL;
          for var R: TFind in TightRows do
            if R.Line = pLine then
              Exit(R.Msg);
        end;
      FRec.Add('FOnlyOwn -> strict private', TH3.Rx(MsgAt(LineFor('FOnlyOwn')), 'strict private'));
      FRec.Add('OwnProc -> strict private', TH3.Rx(MsgAt(LineFor('OwnProc')), 'strict private'));
      FRec.Add('OnlyOwnProt (protected, own class only) -> strict private', TH3.Rx(MsgAt(LineFor('OnlyOwnProt')), 'strict private'));
      FRec.Add('ForKids (protected, descendant only) -> strict protected', TH3.Rx(MsgAt(LineFor('ForKids')), 'strict protected'));
      FRec.Add('ForKidsPublic (public, descendant only) -> protected', TH3.Rx(MsgAt(LineFor('ForKidsPublic')), 'could be protected'));

      // control: the old finding is unchanged
      var Ofp: Integer:= 0;
      for var I: Integer:= 0 to High(All) do
        if TH3.Rx(All[I], 'procedure OwnFilePublic;') then
        begin
          Ofp:= I + 1;
          Break;
        end;
      var Old: TArray<TFind>:= nil;
      for var R: TFind in Rows do
        if R.Line = Ofp then
          Old:= Old + [R];
      FRec.Add('control: OwnFilePublic keeps the old ''could be private'' finding (line *)',
        (Length(Old) = 1) and TH3.Rx(Old[0].Msg, 'Public member .* it could be private$'), 'line ' + IntToStr(Ofp));
      var Twice: Integer:= 0;
      for var R: TFind in Rows do
      begin
        var Same: Integer:= 0;
        for var Q: TFind in Rows do
          if Q.Line = R.Line then
            Inc(Same);
        if Same > 1 then
          Inc(Twice);
      end;
      FRec.Add('control: no member gets two findings', Twice = 0);
      var Nf: TArray<TFind>:= Findings(Fx, Exe, ['lint-all', '--db', TT4fDb.Guard(DbA), '--json']);
      var RuleHits: Integer:= 0;
      for var R: TFind in Nf do
        if TH3.Eq(R.Rule, RuleName) then
          Inc(RuleHits);
      FRec.Add('default OFF: no member-could-be-private finding without --rule', RuleHits = 0);

      // control: without the descendant unit the descendant-only members have no reference left
      TFile.Delete(TPath.Combine(Src, 'UKid.pas'));
      var DbB: string:= Fx.P('b.sqlite');
      TH3.Index(Fx, Exe, Src, DbB);
      var F2: TArray<TFind>:= Findings(Fx, Exe, ['lint-all', '--db', TT4fDb.Guard(DbB), '--config', Fx.P('cfg.json'), '--rule', RuleName, '--json']);
      var T2: TArray<Integer>:= LinesOf(RowsOf(F2, 'UTight.pas'));
      FRec.Add('control: ForKids silent once UKid.pas is gone', not HasLine(T2, LineFor('ForKids')));
      FRec.Add('control: ForKidsPublic silent once UKid.pas is gone', not HasLine(T2, LineFor('ForKidsPublic')));
      FRec.Add('control: FOnlyOwn still reported (no dependence on UKid)', HasLine(T2, LineFor('FOnlyOwn')));
    finally
      LineOf.Free;
    end;

    // control: the existing (1.52 ATLB) findings still fire on their own fixture. In-process, no spawned runner.
    var AtlbSrc: string:= Fx.P('atlb');
    Fx.CopyFixture('tests\autotest\fixtures\v152-ATLB', 'atlb');
    var DbB: string:= Fx.P('b.sqlite');
    TH3.Index(Fx, Exe, AtlbSrc, DbB);
    var FB: TArray<TFind>:= Findings(Fx, Exe, ['lint-all', '--db', TT4fDb.Guard(DbB), '--config', Fx.P('cfg.json'), '--rule', RuleName, '--json']);
    var AtlbOk: Boolean:= True;
    var AtlbDetail: string:= '';
    for var U: string in ['UOwn.pas', 'UShared.pas'] do
    begin
      var AtlbGot: TArray<Integer>:= LinesOf(RowsOf(FB, U));
      var AtlbLines: TArray<string>:= TFile.ReadAllLines(TPath.Combine(AtlbSrc, U));
      for var N: Integer:= 0 to High(AtlbLines) do
        if TRegEx.IsMatch(AtlbLines[N], '\{ \(\+\) \}\s*$') and not HasLine(AtlbGot, N + 1) then  // dl:ok regex-created-in-loop@e8bc -- test code: loop bounded by a few fixture files, regex compile cost irrelevant to the check
        begin
          AtlbOk:= False;
          AtlbDetail:= AtlbDetail + U + ' misses line ' + IntToStr(N + 1) + '; ';
        end
        else if TRegEx.IsMatch(AtlbLines[N], '\{ \(-\) \}\s*$') and HasLine(AtlbGot, N + 1) then  // dl:ok regex-created-in-loop@9bd6 -- test code: loop bounded by a few fixture files, regex compile cost irrelevant to the check
        begin
          AtlbOk:= False;
          AtlbDetail:= AtlbDetail + U + ' reports silent line ' + IntToStr(N + 1) + '; ';
        end;
    end;
    FRec.Add('control: ATLB fixture v152-ATLB (existing findings) passes', AtlbOk and (Length(FB) > 0), AtlbDetail + 'findings=' + IntToStr(Length(FB)));  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs18V156G24RTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18V156G24RTest.T1S18G24RCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18G24RCheck', ['fixture folder indexed (exit *)',
    FiresId + '16', FiresId + '21', FiresId + '28', FiresId + '31', FiresId + '36',
    SilentId + '17', SilentId + '18', SilentId + '20', SilentId + '22', SilentId + '24', SilentId + '26', SilentId + '29', SilentId + '30',
    SilentId + '32', SilentId + '33', SilentId + '34', SilentId + '37', SilentId + '38', SilentId + '41',
    'FOnlyOwn -> strict private', 'OwnProc -> strict private', 'OnlyOwnProt (protected, own class only) -> strict private',
    'ForKids (protected, descendant only) -> strict protected', 'ForKidsPublic (public, descendant only) -> protected',
    'control: OwnFilePublic keeps the old ''could be private'' finding (line *)', 'control: no member gets two findings',
    'default OFF: no member-could-be-private finding without --rule', 'control: ForKids silent once UKid.pas is gone',
    'control: ForKidsPublic silent once UKid.pas is gone', 'control: FOnlyOwn still reported (no dependence on UKid)',
    'control: ATLB fixture v152-ATLB (existing findings) passes']);
  TDUnitX.RegisterTestFixture(TDLT4fs18V156G24RTest);

end.
