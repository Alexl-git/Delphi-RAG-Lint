unit DLT.T4fs9.V151NarrowNarrowParam;

/// <summary>Twin of run_v151_NARROW_narrow_param.ps1: `narrow-param` without --project uses the DB's own project and plans nothing outside it (the library routine is refused outside-roots), --show-bound lists each binding with its reason (JSON and text) and is absent without the flag, and an unpublished handler that only a .dfm assigns is refused dfm-bound.</summary>
/// <remarks>Twin of run_v151_NARROW_narrow_param.ps1. 10 checks as the runner (1:1: L0-L3, B1-B4, D1-D2, same conditions). The fixture is the runner's own tests\autotest\fixtures\v151-NARROW copied to a scratch folder and indexed with `index --project ... --library-db none` into a scratch DB inside the copy (so it IS a project DB), plus a loose copy of that DB outside any _D-RAG folder. No real DB is read. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_NARROW_narrow_param.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9V151NarrowTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1NarrowCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4fs1.Common,
  DLT.T4f.Common;

const
  DetailLen = 300;

function Has(const pRows: TArray<TJSONValue>; const pRoutine: string): Boolean;
begin
  Result:= False;
  for var R: TJSONValue in pRows do
    if TT4s1.Str(R, 'routine').EndsWith(pRoutine, True) then
      Exit(True);
end;

function CountOf(const pRows: TArray<TJSONValue>; const pRoutine, pKind: string): Integer;
begin
  Result:= 0;
  for var R: TJSONValue in pRows do
    if TT4s1.Str(R, 'routine').EndsWith(pRoutine, True) and ((pKind = '') or (TT4s1.Str(R, 'kind') = pKind)) and (TT4s1.Str(R, 'reason') <> '') then
      Inc(Result);
end;

procedure TDLT4fs9V151NarrowTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-narrow');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v151-NARROW', 'fx');
    var Proj: string:= Fx.P('fx\proj\P.dproj');
    var Db: string:= TT4fDb.Guard(Fx.P('fx\proj\_D-RAG\P.sqlite'));
    TDirectory.CreateDirectory(TPath.GetDirectoryName(Db));
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Proj, '--db', Db, '--library-db', 'none']);
    Assert.AreEqual(0, Ix.ExitCode, 'FATAL: index exit ' + IntToStr(Ix.ExitCode) + ' ' + Copy(Ix.Both, 1, DetailLen));
    var Loose: string:= TT4fDb.Guard(Fx.P('loose.sqlite'));
    TFile.Copy(Db, Loose);
    var Keep: TArray<TJSONValue>:= nil;
    try
      var RunJson: TFunc<string, TArray<string>, TJSONValue>:= function(pDb: string; pMore: TArray<string>): TJSONValue
        begin
          var A: TArray<string>:= ['narrow-param', '--db', TT4fDb.Guard(pDb), '--library-db', 'none', '--all', '--plan', '--format', 'json'];
          A:= A + pMore;
          var R: TDLProcResult:= TT3.Go(Fx, A);
          Result:= TJSONObject.ParseJSONValue(R.StdOut.Trim);
          Keep:= Keep + [Result];
        end;
      // L1 no library leak without --project
      var P: TJSONValue:= RunJson(Db, []);
      FRec.Add('L0 control: the project routine narrows', Has(TT4s1.Arr(P, 'fixes'), 'OwnRoutine'));
      FRec.Add('L1 the library routine is not a fix', not Has(TT4s1.Arr(P, 'fixes'), 'LibRoutine'));
      FRec.Add('L2 it is refused outside-roots, with a reason', CountOf(TT4s1.Arr(P, 'refused'), 'LibRoutine', 'outside-roots') = 1);
      var Q: TJSONValue:= RunJson(Loose, []);
      FRec.Add('L3 control: with no own project the anchor is gone and LibRoutine is planned', Has(TT4s1.Arr(Q, 'fixes'), 'LibRoutine'));
      // B1 --show-bound
      var B: TJSONValue:= RunJson(Db, ['--show-bound']);
      var Own: TArray<TJSONValue>:= nil;
      for var E: TJSONValue in TT4s1.Arr(B, 'bound') do
        if TT4s1.Str(E, 'routine').EndsWith('OwnRoutine', True) then
          Own:= Own + [E];
      FRec.Add('B1 a bound array with a row for OwnRoutine', Length(Own) >= 1);
      FRec.Add('B2 the row names member, class and a reason', (Length(Own) >= 1) and (TT4s1.Str(Own[0], 'member') = 'Foo') and (TT4s1.Str(Own[0], 'class') = 'TNpBase') and (TT4s1.Str(Own[0], 'reason') <> ''));
      FRec.Add('B3 no bound key without the flag', (P = nil) or (P.FindValue('bound') = nil));
      var Txt: TDLProcResult:= TT3.Go(Fx, ['narrow-param', '--db', Db, '--library-db', 'none', '--all', '--plan', '--show-bound']);
      FRec.Add('B4 the text form prints a bound line', TRegEx.IsMatch(Txt.Both, '^bound\s+.*OwnRoutine.*Foo.*TNpBase', [roMultiLine, roIgnoreCase]));
      // D1 unpublished handler bound only in a .dfm
      FRec.Add('D1 Handler is refused dfm-bound', CountOf(TT4s1.Arr(P, 'refused'), 'TFrm.Handler', 'dfm-bound') = 1);
      FRec.Add('D2 control: its sibling Plain narrows', Has(TT4s1.Arr(P, 'fixes'), 'TFrm.Plain'));
    finally
      for var K: TJSONValue in Keep do
        K.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs9V151NarrowTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9V151NarrowTest.T1NarrowCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NarrowCheck', ['L0 control: the project routine narrows', 'L1 the library routine is not a fix', 'L2 it is refused outside-roots, with a reason',
    'L3 control: with no own project the anchor is gone and LibRoutine is planned', 'B1 a bound array with a row for OwnRoutine', 'B2 the row names member, class and a reason',
    'B3 no bound key without the flag', 'B4 the text form prints a bound line', 'D1 Handler is refused dfm-bound', 'D2 control: its sibling Plain narrows']);
  TDUnitX.RegisterTestFixture(TDLT4fs9V151NarrowTest);

end.
