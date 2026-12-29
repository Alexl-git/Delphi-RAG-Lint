unit DLT.T4fs14.V167Rcg4Rules;

/// <summary>Twin of run_v167_RCG4_rules.ps1 (1.67 lane RC-G4, PLAN-RULES-167 P2.4): four index-backed rules -- dfm-input-control-on-form-root (G4.1, CheckDfm), explicit-default-property-reference (G4.2, CheckFile, ON by default since 1.67), unused-guard-interface (G4.3, CheckFile) and dfm-component-unused (G4.4, CheckProject, lint-all only). Every fixture project is COPIED to a scratch folder and indexed there into a scratch DB with a scratch COPY of the platform library; per rule: exactly the expected (file, line) pairs report, the same run without --enable reports 0 of an OFF rule (and exactly the FIRE lines of the ON one), no index reports 0, the near rules stay silent on the FIRE lines with every catalog id enabled, and `rules --json` lists id / category / severity / default_enabled.</summary>
/// <remarks>Twin of run_v167_RCG4_rules.ps1. 27 checks as the runner, same order, arms and conditions. The library is TT3s5bLib's scratch copy of the platform library (never the real DB; the whole fixture is skipped, as a SKIP, when no library DB exists -- the runner exits 2 FATAL there). The runner's step of re-staging the engine's rules folder is not a check and is not twinned (the twin spawns the private engine with its own rules). Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_RCG4_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14V167Rcg4RulesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once (skipped when no platform library exists).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1Rcg4Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.T3s5b.Common,
  DLT.T4f.Common;

type
  TFind = record
    Rule: string;
    Key: string;
  end;
  TFinds = TArray<TFind>;

const
  Projects: array[0..3] of string = ('RootInput', 'DefaultProp', 'Guard', 'DfmUnused');
  RuleIds: array[0..3] of string = ('dfm-input-control-on-form-root', 'explicit-default-property-reference', 'unused-guard-interface', 'dfm-component-unused');
  RuleCats: array[0..3] of string = ('structure', 'structure', 'resource-lifetime', 'dead-code');
  RuleSevs: array[0..3] of string = ('hint', 'hint', 'warning', 'hint');
  FireObjects = 5;
  DataModuleRule = 'datamodule-component-unused';
  OnNow: array[0..0] of string = ('dfm-component-unused'); { since 2.9; explicit-default-property-reference is OFF since 2.12 }
  FireRx = '//\s*FIRE\b';

function KeyOf(const pPath: string; pLine: Integer): string;
begin
  Result:= ExtractFileName(pPath.Replace('/', '\')) + ':' + IntToStr(pLine);
end;

function ParseFinds(const pJson: string): TFinds;
begin
  Result:= nil;
  var B: Integer:= pJson.IndexOf('[');
  if B < 0 then Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pJson.Substring(B));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
      begin
        var F: TFind;
        F.Rule:= C4Str(V, 'rule');
        F.Key:= KeyOf(C4Str(V, 'file_path'), C4Int(V, 'start_line'));
        Result:= Result + [F];
      end;
  finally
    J.Free;
  end;
end;

function SortedKeys(const pF: TFinds; const pRule: string): TArray<string>;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Sorted:= True;
    L.Duplicates:= dupIgnore;
    L.CaseSensitive:= False;
    for var F: TFind in pF do
      if F.Rule = pRule then L.Add(F.Key);
    Result:= L.ToStringArray;
  finally
    L.Free;
  end;
end;

function Joined(const pItems: TArray<string>): string;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Sorted:= True;
    L.CaseSensitive:= False;
    L.AddStrings(pItems);
    L.Delimiter:= ',';
    L.StrictDelimiter:= True;
    Result:= L.DelimitedText;
  finally
    L.Free;
  end;
end;

function Same(const pA, pB: TArray<string>): Boolean;
begin
  Result:= Joined(pA) = Joined(pB);
end;

function FireLines(const pPas: string): TArray<string>;
begin
  Result:= nil;
  var N: Integer:= 0;
  for var L: string in TFile.ReadAllLines(pPas) do
  begin
    Inc(N);
    if TRegEx.IsMatch(L, FireRx) then Result:= Result + [KeyOf(pPas, N)];
  end;
end;

function ObjectLine(const pDfm, pName: string): string;
begin
  Result:= '';
  var N: Integer:= 0;
  for var L: string in TFile.ReadAllLines(pDfm) do
  begin
    Inc(N);
    if TRegEx.IsMatch(L, '^\s*object\s+' + TRegEx.Escape(pName) + '\s*:') then Exit(KeyOf(pDfm, N));
  end;
end;

function NearOn(const pF: TFinds; const pNear, pKeys: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var F: TFind in pF do
    if (TArray.IndexOf<string>(pNear, F.Rule) >= 0) and (TArray.IndexOf<string>(pKeys, F.Key) >= 0) then
      Result:= Result + [F.Rule + '@' + F.Key];
end;

function Other(const pF: TFinds; const pId: string; const pWant: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var F: TFind in pF do
    if (F.Rule <> pId) and (TArray.IndexOf<string>(pWant, F.Key) >= 0) then Result:= Result + [F.Rule + '@' + F.Key];
end;

function Spaced(const pItems: TArray<string>): string;
begin
  Result:= string.Join(' ', pItems);
end;

procedure TDLT4fs14V167Rcg4RulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if not TT3s5bLib.Available then Exit;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-rcg4');
  try
    var Lib: string:= TT4fDb.Guard(TT3s5bLib.Path);
    var Work: string:= Fx.Work;
    var Lint: TFunc<string, string, TArray<string>, TFinds>:= function(pFile, pDb: string; pExtra: TArray<string>): TFinds
      begin
        var A: TArray<string>:= ['lint', pFile, '--json'];
        A:= A + pExtra;
        if pDb <> '' then A:= A + ['--db', TT4fDb.Guard(pDb), '--library-db', Lib];
        Result:= ParseFinds(TT3.Go(Fx, A).StdOut);
      end;
    var LintAll: TFunc<string, TArray<string>, TFinds>:= function(pProj: string; pExtra: TArray<string>): TFinds
      begin
        var Out_: string:= TPath.Combine(Work, pProj + '.lintall.json');
        Winapi.Windows.DeleteFile(PChar(Out_));
        var A: TArray<string>:= ['lint-all', '--db', TT4fDb.Guard(TPath.Combine(Work, pProj + '.sqlite')), '--project', TPath.Combine(Work, pProj + '\' + pProj + '.dpr'),
          '--json', '--output', Out_, '--library-db', Lib];
        A:= A + pExtra;
        TT3.Go(Fx, A);
        Result:= if TFile.Exists(Out_) then ParseFinds(TFile.ReadAllText(Out_)) else nil;
      end;

    // Catalog.
    var Cat: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(Fx, ['rules', '--json']).StdOut);
    var Rules: TArray<TJSONObject>:= C4Objs(Cat, 'rules');
    var AllIds: string:= '';
    for var R: TJSONObject in Rules do
      AllIds:= AllIds + (if AllIds = '' then '' else ',') + C4Str(R, 'id');
    var AllArg: TArray<string>:= ['--enable', AllIds];

    // setup: copy + index the four fixture projects.
    for var P: string in Projects do
    begin
      Fx.CopyFixture('tests\fixtures\v167\rcg4\' + P, P);
      TT3.Go(Fx, ['index', '--project', Fx.P(P + '\' + P + '.dpr'), '--db', TT4fDb.Guard(Fx.P(P + '.sqlite')), '--library-db', Lib]);
      FRec.Add('index ' + P, TFile.Exists(Fx.P(P + '.sqlite')), 'no DB written');
    end;
    var NoIdx: string:= Fx.P('noidx');
    TDirectory.CreateDirectory(NoIdx);

    // catalog
    for var I: Integer:= 0 to High(RuleIds) do
    begin
      var Row: TJSONObject:= nil;
      for var R: TJSONObject in Rules do
        if C4Str(R, 'id') = RuleIds[I] then
        begin
          Row:= R;
          Break;
        end;
      FRec.Add('rules --json: ' + RuleIds[I], (Row <> nil) and (C4Str(Row, 'category') = RuleCats[I]) and (C4Str(Row, 'default_severity') = RuleSevs[I]) and
        (C4IsTrue(Row, 'default_enabled') = MatchStr(RuleIds[I], OnNow)), if Row = nil then 'no row' else Row.ToJSON);
    end;

    // G4.1
    var Id: string:= RuleIds[0];
    var Db: string:= Fx.P('RootInput.sqlite');
    var Root: string:= Fx.P('RootInput\uRoot.pas');
    var Want: TArray<string>:= nil;
    for var N: string in ['Edit1', 'Memo1', 'ComboBox1', 'CheckBox1', 'cxTextEdit1'] do
      Want:= Want + [ObjectLine(Fx.P('RootInput\uRoot.dfm'), N)];
    var Got: TFinds:= Lint(Root, Db, ['--enable', Id]);
    FRec.Add('G4.1 fires on the five root input controls, nothing else (panel children, button, label, TcxLabel silent)', Same(SortedKeys(Got, Id), Want),
      'got=' + Spaced(SortedKeys(Got, Id)) + ' want=' + Spaced(Want));
    Got:= Lint(Fx.P('RootInput\uFrame.pas'), Db, ['--enable', Id]);
    FRec.Add('G4.1 near-miss: an edit on a frame root is silent', Length(SortedKeys(Got, Id)) = 0, 'got=' + Spaced(SortedKeys(Got, Id)));
    Got:= Lint(Root, Db, []);
    FRec.Add('G4.1 positive control: rule OFF -> 0', Length(SortedKeys(Got, Id)) = 0, 'got=' + Spaced(SortedKeys(Got, Id)));
    TFile.Copy(Fx.P('RootInput\uRoot.pas'), TPath.Combine(NoIdx, 'uRoot.pas'), True);
    TFile.Copy(Fx.P('RootInput\uRoot.dfm'), TPath.Combine(NoIdx, 'uRoot.dfm'), True);
    Got:= Lint(TPath.Combine(NoIdx, 'uRoot.pas'), '', ['--enable', Id]);
    FRec.Add('G4.1 without an index -> 0', Length(SortedKeys(Got, Id)) = 0, 'got=' + Spaced(SortedKeys(Got, Id)));
    Got:= Lint(Root, Db, AllArg);
    var Oth: TArray<string>:= Other(Got, Id, Want);
    FRec.Add('G4.1 overlap: every other id silent on the FIRE lines', Length(Oth) = 0, 'other=' + Spaced(Oth));

    // G4.2
    Id:= RuleIds[1];
    Db:= Fx.P('DefaultProp.sqlite');
    var Pas: string:= Fx.P('DefaultProp\uDefaultProp.pas');
    Want:= FireLines(Pas);
    Got:= Lint(Pas, Db, ['--enable', Id]);
    FRec.Add('G4.2 fires on L.Items[..], SL.Strings[..], B.Item[..], L.Items [..] only (TCollection.Items, Self, cast, with silent)', Same(SortedKeys(Got, Id), Want),
      'got=' + Spaced(SortedKeys(Got, Id)) + ' want=' + Spaced(Want));
    TDLProcess.PlainDefaults:= True;
    Got:= Lint(Pas, Db, []);
    TDLProcess.PlainDefaults:= False;
    FRec.Add('G4.2 OFF by default since 2.12: a plain lint without --enable reports none of the FIRE lines', (Length(Want) > 0) and (Length(SortedKeys(Got, Id)) = 0),
      'got=' + Spaced(SortedKeys(Got, Id)) + ' want=' + Spaced(Want));
    TFile.Copy(Pas, TPath.Combine(NoIdx, 'uDefaultProp.pas'), True);
    Got:= Lint(TPath.Combine(NoIdx, 'uDefaultProp.pas'), '', ['--enable', Id]);
    FRec.Add('G4.2 without an index -> 0', Length(SortedKeys(Got, Id)) = 0, 'got=' + Spaced(SortedKeys(Got, Id)));
    Got:= Lint(Pas, Db, AllArg);
    Oth:= Other(Got, Id, Want);
    FRec.Add('G4.2 overlap: every other id silent on the FIRE lines', Length(Oth) = 0, 'other=' + Spaced(Oth));

    // G4.3
    Id:= RuleIds[2];
    Db:= Fx.P('Guard.sqlite');
    Pas:= Fx.P('Guard\uUse.pas');
    Want:= FireLines(Pas);
    Got:= Lint(Pas, Db, ['--enable', Id]);
    FRec.Add('G4.3 fires on AcquireLock(..); FLocker.Lock; BeginBatch; only (kept result, IFoo, Integer, constructor silent)', Same(SortedKeys(Got, Id), Want),
      'got=' + Spaced(SortedKeys(Got, Id)) + ' want=' + Spaced(Want));
    Got:= Lint(Pas, Db, []);
    FRec.Add('G4.3 positive control: rule OFF -> 0', Length(SortedKeys(Got, Id)) = 0, 'got=' + Spaced(SortedKeys(Got, Id)));
    TFile.Copy(Pas, TPath.Combine(NoIdx, 'uUse.pas'), True);
    Got:= Lint(TPath.Combine(NoIdx, 'uUse.pas'), '', ['--enable', Id]);
    FRec.Add('G4.3 without an index -> 0', Length(SortedKeys(Got, Id)) = 0, 'got=' + Spaced(SortedKeys(Got, Id)));
    Got:= LintAll('Guard', AllArg);
    var Near: TArray<string>:= NearOn(Got, ['function-result-ignored', 'ignored-must-use-result', 'discarded-effect-free-result'], Want);
    FRec.Add('G4.3 overlap: function-result-ignored / ignored-must-use-result / discarded-effect-free-result silent on the FIRE lines (lint-all, all ids)', Length(Near) = 0,
      'near=' + Spaced(Near));
    FRec.Add('G4.3 overlap run reported the rule itself on the FIRE lines', Same(SortedKeys(Got, Id), Want), 'got=' + Spaced(SortedKeys(Got, Id)));

    // G4.4
    Id:= RuleIds[3];
    Want:= nil;
    for var U: string in ['uDfm', 'uDm'] do
      for var L: string in TFile.ReadAllLines(Fx.P('DfmUnused\' + U + '.pas')) do
      begin
        var M: TMatch:= TRegEx.Match(L, '^\s*(\w+)\s*:\s*\w+\s*;\s*\{\s*FIRE\s*\}');
        if M.Success then Want:= Want + [ObjectLine(Fx.P('DfmUnused\' + U + '.dfm'), M.Groups[1].Value)];
      end;
    FRec.Add('G4.4 fixture names five FIRE objects', Length(Want) = FireObjects, 'want=' + Spaced(Want));
    Got:= LintAll('DfmUnused', ['--enable', Id, '--disable', DataModuleRule]);
    FRec.Add('G4.4 fires on qryOld, tmrIdle, alUnused, actDead, qryLonely only (links, events, code refs, FindComponent, cross-form link, used nested action, controls, grid parts, fields silent)',
      Same(SortedKeys(Got, Id), Want), 'got=' + Spaced(SortedKeys(Got, Id)) + ' want=' + Spaced(Want));
    Got:= LintAll('DfmUnused', []);
    { 2.11: the query of the data module is reported by datamodule-component-unused, not by both rules }
    Want:= Copy(Want, 0, Length(Want) - 1);
    FRec.Add('G4.4 ON by default (2.9): a plain lint-all without --enable reports exactly the FIRE objects', (Length(Want) > 0) and Same(SortedKeys(Got, Id), Want)
      and (Length(SortedKeys(Got, DataModuleRule)) = 1),
      'got=' + Spaced(SortedKeys(Got, Id)) + ' want=' + Spaced(Want));
    Got:= LintAll('DfmUnused', ['--disable', Id]);
    FRec.Add('G4.4 positive control: rule OFF -> 0', Length(SortedKeys(Got, Id)) = 0, 'got=' + Spaced(SortedKeys(Got, Id)));
    Got:= Lint(Fx.P('DfmUnused\uDfm.pas'), Fx.P('DfmUnused.sqlite'), ['--enable', Id]);
    FRec.Add('G4.4 is lint-all only: per-file lint reports 0', Length(SortedKeys(Got, Id)) = 0, 'got=' + Spaced(SortedKeys(Got, Id)));
    Got:= LintAll('DfmUnused', AllArg);
    var PasKeys: TArray<string>:= nil;
    for var U: string in ['uDfm', 'uDm'] do
    begin
      var N: Integer:= 0;
      for var L: string in TFile.ReadAllLines(Fx.P('DfmUnused\' + U + '.pas')) do
      begin
        Inc(N);
        if TRegEx.IsMatch(L, '\{\s*FIRE\s*\}') then PasKeys:= PasKeys + [U + '.pas:' + IntToStr(N)];
      end;
    end;
    Near:= NearOn(Got, ['unused-public-symbol', 'unused-private-member', 'unconnected-control', 'form-object-without-field'], Want + PasKeys);
    FRec.Add('G4.4 overlap / step-0: unused-public-symbol, unused-private-member, unconnected-control, form-object-without-field silent on the FIRE objects', Length(Near) = 0,
      'near=' + Spaced(Near));
    Cat.Free;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs14V167Rcg4RulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14V167Rcg4RulesTest.T1Rcg4Check(const pId: string);
begin
  if not TT3s5bLib.Available then
    Assert.Pass('SKIP: no platform library DB at ' + TT3s5bLib.Source);
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= nil;
  for var P: string in Projects do
    Result:= Result + ['index ' + P];
  for var R: string in RuleIds do
    Result:= Result + ['rules --json: ' + R];
  Result:= Result + [
    'G4.1 fires on the five root input controls, nothing else (panel children, button, label, TcxLabel silent)', 'G4.1 near-miss: an edit on a frame root is silent',
    'G4.1 positive control: rule OFF -> 0', 'G4.1 without an index -> 0', 'G4.1 overlap: every other id silent on the FIRE lines',
    'G4.2 fires on L.Items[..], SL.Strings[..], B.Item[..], L.Items [..] only (TCollection.Items, Self, cast, with silent)',
    'G4.2 OFF by default since 2.12: a plain lint without --enable reports none of the FIRE lines', 'G4.2 without an index -> 0',
    'G4.2 overlap: every other id silent on the FIRE lines',
    'G4.3 fires on AcquireLock(..); FLocker.Lock; BeginBatch; only (kept result, IFoo, Integer, constructor silent)', 'G4.3 positive control: rule OFF -> 0',
    'G4.3 without an index -> 0',
    'G4.3 overlap: function-result-ignored / ignored-must-use-result / discarded-effect-free-result silent on the FIRE lines (lint-all, all ids)',
    'G4.3 overlap run reported the rule itself on the FIRE lines', 'G4.4 fixture names five FIRE objects',
    'G4.4 fires on qryOld, tmrIdle, alUnused, actDead, qryLonely only (links, events, code refs, FindComponent, cross-form link, used nested action, controls, grid parts, fields silent)',
    'G4.4 ON by default (2.9): a plain lint-all without --enable reports exactly the FIRE objects', 'G4.4 positive control: rule OFF -> 0', 'G4.4 is lint-all only: per-file lint reports 0',
    'G4.4 overlap / step-0: unused-public-symbol, unused-private-member, unconnected-control, form-object-without-field silent on the FIRE objects'];
end;

// positive-control: dfm-input-control-on-form-root
// positive-control: explicit-default-property-reference
// positive-control: unused-guard-interface
// positive-control: dfm-component-unused

initialization
  TC4Registry.Add('T1Rcg4Check', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs14V167Rcg4RulesTest);

end.
