unit DLT.V250fpfix257.Rules;

/// <summary>FPFIX25-7 (2.5, rule FP): eight narrow fixes, each with a positive control that still fires. field-created-not-freed: TFoo.Create(Application) names an owner. free-of-parameter: a routine named Free* / Destroy* / Dispose* / Release* / Cleanup* exists to free its argument. hides-ancestor-virtual: a method that implements a member of a resolved interface ancestor is no redeclaration. argument-narrows: a NativeInt Tag handed to an Integer parameter is no narrowing. quit-from-thread: a call under a dl:ok halt-in-library review is deliberate. ui-access-in-thread-typed: PostMessage(Form.Handle, ..) reads the handle only. identifier-case-mismatch: a lower-case field of a record another unit declares (a C mirror) is not respelled. rtti-unavailable: a published record property on a class with its own Writer and Reader is streamed by that pair, not by TWriter.</summary>
/// <remarks>Fixtures: tests\lint-project\fpfix257\src (one unit per case) with the ui-thread-typed and quit-from-thread stub libraries, three scratch indexes. The engine is TT3.Exe (DLTESTER_ENGINE_EXE selects it, so the same area runs RED on the base engine and GREEN on the fixed one). Category v250fpfix257.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One test per check.</summary>
  [TestFixture]
  [Category('v250fpfix257')]
  TDLV250Fpfix257Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check id.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250Fpfix257Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  IdFcnfApp    = 'fcnf1 TStringList.Create(Application) names an owner: 0 findings';
  IdFcnfPlain  = 'fcnf2 POSITIVE CONTROL: Create with no owner and no Free still fires (1)';
  IdFopFree    = 'fop1 FreeParts(AParts) frees its argument by contract: 0 findings';
  IdFopPlain   = 'fop2 POSITIVE CONTROL: UsePart frees a lent parameter and still fires (1)';
  IdHidImpl    = 'hid1 Draw implements IFxDrawer.Draw: 0 findings';
  IdHidPlain   = 'hid2 POSITIVE CONTROL: Draw with no interface still hides the ancestor virtual (1)';
  IdNarrowTag  = 'narrow1 a NativeInt Tag handed to an Integer parameter: no finding, the Int64 variable still fires (1)';
  IdQuitMarked = 'quit1 ExitProcess under a dl:ok halt-in-library review: 0 findings';
  IdQuitPlain  = 'quit2 POSITIVE CONTROL: the same call with no review still fires (1)';
  IdUiPost     = 'ui1 PostMessage(FForm.Handle, ..): 0 findings';
  IdUiHandle   = 'ui2 POSITIVE CONTROL: H:= FForm.Handle in thread code still fires (1)';
  IdRttiSelf   = 'rtti1 published record property on a class with its own Writer and Reader: 0 findings';
  IdRttiHalf   = 'rtti2 POSITIVE CONTROL: the same property on a class with only a Writer still fires (1)';
  IdCastPair   = 'cast1 Y:= X; if X is T then T(Y): 0 findings';
  IdCastOther  = 'cast2 POSITIVE CONTROL: Y reassigned from another object, T(Y) still fires (1)';
  IdOwnedComp  = 'own1 TComponentList.Add(Chart) then Chart.Free: 0 findings (the list extracts a freed component)';
  IdOwnedObj   = 'own2 POSITIVE CONTROL: the same shape on a TObjectList still fires (1)';
  IdCaseMirror = 'case1 P.Row against the C mirror field row: no finding, a mixed-case record field and a class field still fire (2)';

/// <summary>Findings of one rule in one fixture unit.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pDb">The project index.</param>
/// <param name="pUnit">Fixture unit file name.</param>
/// <param name="pRule">Rule id.</param>
/// <param name="pExtra">Extra lint switches.</param>
/// <returns>The findings of that rule.</returns>
function Hits(pFx: TC4Fx; const pDb, pUnit, pRule: string; const pExtra: array of string): TArray<TTwinFind>;
begin
  var A: TArray<string>:= ['lint', pFx.P('src\' + pUnit), '--db', pDb, '--rule', pRule];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= nil;
  for var F: TTwinFind in TT3.Finds(pFx, A) do
    if SameText(F.Rule, pRule) then
      Result:= Result + [F];
end;

procedure TDLV250Fpfix257Test.SetupFixture;
var
  Fx    : TC4Fx;
  Db    : string;
  LibUi : string;
  LibQf : string;
  function Count(const pUnit, pRule: string; const pExtra: array of string): Integer;
  begin
    Result:= Length(Hits(Fx, Db, pUnit, pRule, pExtra));
  end;
  procedure Check(const pId, pUnit, pRule: string; pWant: Integer; const pExtra: array of string);
  begin
    var N: Integer:= Count(pUnit, pRule, pExtra);
    FRec.Add(pId, N = pWant, 'hits=' + IntToStr(N) + ' want=' + IntToStr(pWant));  // dl:ok string-equality-comparison@5458 -- REVIEWED 2026-12-23 FPFIX25-7: N and pWant are Integers; the rule cannot type the inline var (FPFIX25-1 owns that shape)
  end;
begin
  FRec:= TC4Rec.Create;
  Fx:= TC4Fx.Create('v250fpfix257');
  try
    TT5.Stage(Fx, 'tests\lint-project\fpfix257\src', 'src');
    TT5.Stage(Fx, 'tests\lint-project\ui-thread-typed\lib', 'libui');
    TT5.Stage(Fx, 'tests\lint-project\quit-from-thread\lib', 'libqf');
    Db   := Fx.P('fx.sqlite');
    LibUi:= Fx.P('libui.sqlite');
    LibQf:= Fx.P('libqf.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    TT3.Go(Fx, ['index', Fx.P('libui'), '--db', LibUi]);
    TT3.Go(Fx, ['index', Fx.P('libqf'), '--db', LibQf]);

    Check(IdFcnfApp, 'uFxFcnfApp.pas', 'field-created-not-freed', 0, []);
    Check(IdFcnfPlain, 'uFxFcnfPlain.pas', 'field-created-not-freed', 1, []);
    Check(IdFopFree, 'uFxFopFree.pas', 'free-of-parameter', 0, []);
    Check(IdFopPlain, 'uFxFopPlain.pas', 'free-of-parameter', 1, []);
    Check(IdHidImpl, 'uFxHidImpl.pas', 'hides-ancestor-virtual', 0, []);
    Check(IdHidPlain, 'uFxHidPlain.pas', 'hides-ancestor-virtual', 1, []);
    Check(IdNarrowTag, 'uFxNarrow.pas', 'argument-narrows', 1, []);
    Check(IdQuitMarked, 'uFxQuitMarked.pas', 'quit-from-thread', 0, ['--enable', 'quit-from-thread', '--library-db', LibQf]);
    Check(IdQuitPlain, 'uFxQuitPlain.pas', 'quit-from-thread', 1, ['--enable', 'quit-from-thread', '--library-db', LibQf]);
    Check(IdUiPost, 'uFxUiPost.pas', 'ui-access-in-thread-typed', 0, ['--library-db', LibUi]);
    Check(IdUiHandle, 'uFxUiHandle.pas', 'ui-access-in-thread-typed', 1, ['--library-db', LibUi]);
    Check(IdRttiSelf, 'uFxRttiSelf.pas', 'rtti-unavailable', 0, []);
    Check(IdRttiHalf, 'uFxRttiPlain.pas', 'rtti-unavailable', 1, []);
    Check(IdCastPair, 'uFxCastPaired.pas', 'unsafe-typecast-without-is', 0, ['--enable', 'unsafe-typecast-without-is']);
    Check(IdCastOther, 'uFxCastPairedPlain.pas', 'unsafe-typecast-without-is', 1, ['--enable', 'unsafe-typecast-without-is']);
    Check(IdOwnedComp, 'uFxOwnedComp.pas', 'free-of-owned-item', 0, []);
    Check(IdOwnedObj, 'uFxOwnedObj.pas', 'free-of-owned-item', 1, []);
    Check(IdCaseMirror, 'uFxMirrorUse.pas', 'identifier-case-mismatch', 2, []);
  finally
    Fx.Free;
  end;
end;

procedure TDLV250Fpfix257Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV250Fpfix257Test.V250Fpfix257Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250Fpfix257Check', [IdFcnfApp, IdFcnfPlain, IdFopFree, IdFopPlain, IdHidImpl, IdHidPlain, IdNarrowTag,
    IdQuitMarked, IdQuitPlain, IdUiPost, IdUiHandle, IdRttiSelf, IdRttiHalf, IdCaseMirror, IdCastPair, IdCastOther, IdOwnedComp, IdOwnedObj]);
  TDUnitX.RegisterTestFixture(TDLV250Fpfix257Test);
end.
