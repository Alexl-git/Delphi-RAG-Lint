unit DLT.T4bs5.V156Fixtaint;

/// <summary>Twin of run_v156_FIXTAINT.ps1 (1.56 FIX-TAINT): a VALUE row (Length / IntToStr of a tainted string) is no taint carrier (V1), the sink row's own CWE prints for XPath (CWE-643) and LDAP (CWE-90) rows (V2), a project `external` import of a catalogued API is still the sink while a project METHOD of the same name is project code (V3), the run's merged config reaches the exception hook (V4), a site reached directly and through an exception is ONE finding with both paths and an exception object at a handler sink is no source (V5), TFDQuery.Open(concatenated SQL) gives the SQL rule only (V6); positive control: DeleteFile(GetEnvironmentVariable) still fires taint-path-traversal.</summary>
/// <remarks>Same 14 checks as the runner. Fixtures: tests\fixtures\v156-fixtaint, tests\lint-project\taint156b, tests\lint-project\taintexc, each indexed into a scratch DB from the repo folder (read only). Rules come from beside the lane engine. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_FIXTAINT.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5V156FixtaintTest = class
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
    procedure T1V156FixtaintCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

type
  /// <summary>One taint-* finding.</summary>
  TTaint = record
    Rule: string;
    Line: Integer;
    Msg: string;
    Paths: Integer;
  end;

/// <summary>The taint-* findings of a lint-all --json --quiet run.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pDb">The index DB.</param>
/// <param name="pExtra">Extra arguments.</param>
/// <returns>The findings whose rule starts with taint-.</returns>
function Findings(pFx: TC4Fx; const pDb: string; const pExtra: array of string): TArray<TTaint>;
begin
  Result:= nil;
  var A: TArray<string>:= ['lint-all', '--db', pDb, '--json', '--quiet'];
  for var S: string in pExtra do
    A:= A + [S];
  var Txt: string:= TT3.Go(pFx, A).StdOut;
  var B: Integer:= Txt.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J is TJSONArray then
      for var E: TJSONValue in TJSONArray(J) do
        if E.GetValue<string>('rule', '').StartsWith('taint-') then
        begin
          var T: TTaint;
          T.Rule:= E.GetValue<string>('rule', '');
          T.Line:= E.GetValue<Integer>('start_line', -1);
          T.Msg:= E.GetValue<string>('message', '');
          var P: TJSONValue:= E.FindValue('paths');
          T.Paths:= (if P is TJSONArray then TJSONArray(P).Count else 0);
          Result:= Result + [T];
        end;
  finally
    J.Free;
  end;
end;

/// <summary>The findings of one line.</summary>
/// <param name="pAll">The findings.</param>
/// <param name="pLine">The line.</param>
/// <returns>The matches.</returns>
function AtLine(const pAll: TArray<TTaint>; pLine: Integer): TArray<TTaint>;
begin
  Result:= nil;
  for var T: TTaint in pAll do
    if T.Line = pLine then
      Result:= Result + [T];
end;

/// <summary>The findings whose message matches a regex.</summary>
/// <param name="pAll">The findings.</param>
/// <param name="pPattern">The pattern.</param>
/// <returns>The matches.</returns>
function MsgMatch(const pAll: TArray<TTaint>; const pPattern: string): TArray<TTaint>;
begin
  Result:= nil;
  for var T: TTaint in pAll do
    if TT4s.Rx(T.Msg, pPattern) then
      Result:= Result + [T];
end;

procedure TDLT4bs5V156FixtaintTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5taint');
  try
    var Src: TStringList:= TStringList.Create;
    try
      Src.Text:= TFile.ReadAllText(TT4s.Repo('tests\fixtures\v156-fixtaint\uFixTaint.pas'));
      var LineOf: TFunc<string, Integer>:=
        function(pMarker: string): Integer
        begin
          for var I: Integer:= 0 to Src.Count - 1 do
            if Src[I].Contains('{ ' + pMarker + ' }') then
              Exit(I + 1);
          raise EArgumentException.Create('marker ' + pMarker + ' not in the fixture');
        end;
      var Idx: TFunc<string, string, string>:=
        function(pDir, pName: string): string
        begin
          Result:= Fx.P(pName + '.sqlite');
          TT3.Go(Fx, ['index', pDir, '--db', Result]);
        end;
      var Db: string:= Idx(TT4s.Repo('tests\fixtures\v156-fixtaint'), 'fx');
      var All: TArray<TTaint>:= Findings(Fx, Db, []);
      var Ctl: TArray<TTaint>:= AtLine(All, LineOf('STRPATH'));
      FRec.Add('POSITIVE CONTROL: a string path (GetEnvironmentVariable -> DeleteFile) still fires taint-path-traversal', (Length(Ctl) = 1) and (Ctl[0].Rule = 'taint-path-traversal'), 'got ' + IntToStr(Length(Ctl)));
      for var M: string in ['INTVAL', 'LENPATH', 'LENCMD'] do
        FRec.Add('V1 value row gives no finding (' + M + ')', Length(AtLine(All, LineOf(M))) = 0, 'a finding fired');
      var E: TArray<TTaint>:= AtLine(All, LineOf('EXTSINK'));
      FRec.Add('V3 project `external` WinExec import is the catalogued sink', (Length(E) = 1) and (E[0].Rule = 'taint-command-injection'), 'got ' + IntToStr(Length(E)));
      FRec.Add('V3 control: a project METHOD named WinExec is project code, no finding', Length(AtLine(All, LineOf('PRJSINK'))) = 0, 'fired');
      var O: TArray<TTaint>:= AtLine(All, LineOf('OPENSQL'));
      FRec.Add('V6 TFDQuery.Open(concatenated SQL) = the SQL rule only', (Length(O) = 1) and (O[0].Rule = 'taint-sql-injection'), 'got ' + IntToStr(Length(O)));
      FRec.Add('V6 constant SQL: no finding', Length(AtLine(All, LineOf('OPENCONST'))) = 0, 'fired');
      FRec.Add('V5 an exception object at a handler sink is no source of its own', Length(AtLine(All, LineOf('HANDLER'))) = 0, 'fired');
      var D: TArray<TTaint>:= AtLine(All, LineOf('DUP'));
      FRec.Add('V5 a site reached directly AND through an exception = ONE finding', Length(D) = 1, 'got ' + IntToStr(Length(D)));
      FRec.Add('V5 the merged finding keeps both paths', (Length(D) = 1) and (D[0].Paths >= 2), 'paths=' + (if Length(D) = 1 then IntToStr(D[0].Paths) else '-'));
      var DbB: string:= Idx(TT4s.Repo('tests\lint-project\taint156b'), 'b');
      var B: TArray<TTaint>:= Findings(Fx, DbB, []);
      var X: TArray<TTaint>:= MsgMatch(B, 'selectNodes');
      var L: TArray<TTaint>:= MsgMatch(B, 'ldap_search_s');
      FRec.Add('V2 XPath row prints CWE-643', (Length(X) >= 1) and TT4s.Rx(X[0].Msg, 'CWE-643'), 'n=' + IntToStr(Length(X)));
      FRec.Add('V2 LDAP row prints CWE-90', (Length(L) >= 1) and TT4s.Rx(L[0].Msg, 'CWE-90'), 'n=' + IntToStr(Length(L)));
      var DbE: string:= Idx(TT4s.Repo('tests\lint-project\taintexc'), 'e');
      var Plain: TArray<TTaint>:= Findings(Fx, DbE, []);
      FRec.Add('V4 control: the exception fixture has taint findings without a config', Length(Plain) >= 5, 'got ' + IntToStr(Length(Plain)));  // dl:ok magic-literal@b866 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
      TFile.WriteAllText(Fx.P('off.json'), '{"taint":{"disable":["paramstr"]}}');
      var Off: TArray<TTaint>:= Findings(Fx, DbE, ['--config', Fx.P('off.json')]);
      FRec.Add('V4 "disable": ["paramstr"] silences exception paths too', Length(Off) = 0, 'got ' + IntToStr(Length(Off)));
    finally
      Src.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5V156FixtaintTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5V156FixtaintTest.T1V156FixtaintCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V156FixtaintCheck', ['POSITIVE CONTROL: a string path (GetEnvironmentVariable -> DeleteFile) still fires taint-path-traversal',
    'V1 value row gives no finding (INTVAL)', 'V1 value row gives no finding (LENPATH)', 'V1 value row gives no finding (LENCMD)',
    'V3 project `external` WinExec import is the catalogued sink', 'V3 control: a project METHOD named WinExec is project code, no finding',
    'V6 TFDQuery.Open(concatenated SQL) = the SQL rule only', 'V6 constant SQL: no finding', 'V5 an exception object at a handler sink is no source of its own',
    'V5 a site reached directly AND through an exception = ONE finding', 'V5 the merged finding keeps both paths', 'V2 XPath row prints CWE-643', 'V2 LDAP row prints CWE-90',
    'V4 control: the exception fixture has taint findings without a config', 'V4 "disable": ["paramstr"] silences exception paths too']);
  TDUnitX.RegisterTestFixture(TDLT4bs5V156FixtaintTest);

end.
