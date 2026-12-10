unit DLT.T4fs19.V167DoclfrNolibKeeps;

/// <summary>Twin of run_v167_DOCLFR_nolib_keeps_library_targets.ps1: a resolve pass run WITHOUT a library store KEEPS the library targets (refs.external_target / external_kind) of the last library run -- read targets (value, parenless-call, proc-value), type_use targets and call / member-access targets, row for row -- and says so on stderr; a DB never resolved against the library holds none (positive control); a resolve pass WITH a stand-in library that declares none of the names clears the read and type_use targets (positive control: the comparison can fail).</summary>
/// <remarks>Twin of run_v167_DOCLFR_nolib_keeps_library_targets.ps1. The 7 checks of the runner (s1, c1-c4, p1, p2), one test case each, same conditions. Fixture tests\autotest\fixtures\v1511-RES built through TT46.BuildRes (lib.sqlite, proj.sqlite with --library-db, nolib.sqlite); every index run passes --db under the scratch folder; no real DB. The runner's Compare-Object counts are reproduced as a multiset difference of the snapshot lines. Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_DOCLFR_nolib_keeps_library_targets.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19V167DoclfrTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the engine calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S19V167DoclfrCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

const
  IdS1 = 's1 sanity: the library run wrote read targets of every kind (value, parenless-call, proc-value), type_use and call targets';
  IdC1 = 'c1 no-library resolve pass keeps every library READ target (11)';
  IdC2 = 'c2 no-library resolve pass keeps every type_use target (2)';
  IdC3 = 'c3 no-library resolve pass keeps every call / member-access target (22)';
  IdC4 = 'c4 stderr warns that the library bindings are kept';
  IdP1 = 'p1 POSITIVE CONTROL: a DB never resolved against the library holds no read / type_use target';
  IdP2 = 'p2 POSITIVE CONTROL: a resolve pass WITH a library that declares none of the names clears them (the c1/c2 comparison reports 11 + 2 lost)';

type
  TKindSel = (ksRead, ksType, ksCall);

/// <summary>The runner's Snap: one line per ref that carries a library target and matches the kind selection.</summary>
function Snap(const pRows: TTwinRows; pSel: TKindSel): TArray<string>;
begin
  Result:= nil;
  for var R: Integer:= 0 to pRows.Count - 1 do
  begin
    var K: string:= pRows.Cell(R, 'kind');
    var Hit: Boolean;
    if pSel = ksRead then
      Hit:= K = 'read'
    else if pSel = ksType then
      Hit:= K = 'type_use'
    else
      Hit:= (K = 'call') or (K = 'member-access');
    if Hit and (pRows.Cell(R, 'target') <> '') then
      Result:= Result + [Format('%s|%s|%s|%s|%s|%s=%s[%s]', [ExtractFileName(pRows.Cell(R, 'path').Replace('/', '\')), pRows.Cell(R, 'encl'),
        pRows.Cell(R, 'line'), K, pRows.Cell(R, 'name'), pRows.Cell(R, 'recv'), pRows.Cell(R, 'target'), pRows.Cell(R, 'xkind')])];
  end;
end;

/// <summary>The runner's Lost: Compare-Object count = lines of either side with no partner on the other (multiset symmetric difference, duplicates counted).</summary>
function Lost(const pBefore, pAfter: TArray<string>): Integer;
begin
  var Counts: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  try
    for var S: string in pBefore do
      begin
        var N: Integer;
        if not Counts.TryGetValue(S, N) then
          N:= 0;
        Counts.AddOrSetValue(S, N + 1);
      end;
    for var S: string in pAfter do
      begin
        var N: Integer;
        if not Counts.TryGetValue(S, N) then
          N:= 0;
        Counts.AddOrSetValue(S, N - 1);
      end;
    Result:= 0;
    for var V: Integer in Counts.Values do
      Inc(Result, Abs(V));
  finally
    Counts.Free;
  end;
end;

procedure TDLT4fs19V167DoclfrTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs19-doclfr');
  try
    var Res: TT46Res:= TT46.BuildRes(Fx);
    var Code: string:= Fx.P('code');
    var Refs: TTwinRows:= TT46.ResRefs(Fx, Res.Proj);
    var LibRead: TArray<string>:= Snap(Refs, ksRead);
    var LibType: TArray<string>:= Snap(Refs, ksType);
    var LibCall: TArray<string>:= Snap(Refs, ksCall);
    var Missing: Integer:= 0;
    for var Kind: string in ['value', 'parenless-call', 'proc-value'] do
    begin
      var Seen: Boolean:= False;
      for var R: Integer:= 0 to Refs.Count - 1 do
        if (Refs.Cell(R, 'kind') = 'read') and (Refs.Cell(R, 'target') <> '') and (Refs.Cell(R, 'xkind') = Kind) then
          Seen:= True;
      if not Seen then
        Inc(Missing);
    end;
    FRec.Add(IdS1, (Missing = 0) and (Length(LibType) > 0) and (Length(LibCall) > 0),
      Format('missing read kinds: %d; reads=%d types=%d calls=%d', [Missing, Length(LibRead), Length(LibType), Length(LibCall)]));

    // c1-c4: a resolve pass with NO library store keeps them
    var Keep: string:= Fx.P('keep.sqlite');
    TFile.Copy(Res.Proj, Keep);
    var Log: string:= TT3.Go(Fx, ['index', Code, '--db', Keep, '--resolve-only']).Both;
    var After: TTwinRows:= TT46.ResRefs(Fx, Keep);
    var ARead: TArray<string>:= Snap(After, ksRead);
    var AType: TArray<string>:= Snap(After, ksType);
    var ACall: TArray<string>:= Snap(After, ksCall);
    var N: Integer:= Lost(LibRead, ARead);
    FRec.Add(IdC1, (Length(LibRead) > 0) and (N = 0), Format('after=%d differing=%d', [Length(ARead), N]));
    N:= Lost(LibType, AType);
    FRec.Add(IdC2, (Length(LibType) > 0) and (N = 0), Format('after=%d differing=%d', [Length(AType), N]));
    N:= Lost(LibCall, ACall);
    FRec.Add(IdC3, (Length(LibCall) > 0) and (N = 0), Format('after=%d differing=%d', [Length(ACall), N]));
    FRec.Add(IdC4, Log.Contains('library bindings are kept from the last library run'), Log);

    // p1: without a library store nothing is written in the first place
    var Bare: TTwinRows:= TT46.ResRefs(Fx, Res.NoLib);
    var Leak: Integer:= 0;
    for var R: Integer:= 0 to Bare.Count - 1 do
      if ((Bare.Cell(R, 'kind') = 'read') or (Bare.Cell(R, 'kind') = 'type_use')) and (Bare.Cell(R, 'target') <> '') then
        Inc(Leak);
    FRec.Add(IdP1, Leak = 0, 'rows=' + IntToStr(Leak));

    // p2: a library pass that answers nothing DOES clear them -- the comparison can fail
    Fx.Put('lib2\ResLibOther.pas', 'unit ResLibOther;'#10#10'interface'#10#10'procedure OtherProc;'#10#10'implementation'#10#10'procedure OtherProc;'#10'begin'#10'end;'#10#10'end.'#10);
    var Lib2: string:= Fx.P('lib2.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib2'), '--db', Lib2]);
    var Clr: string:= Fx.P('clear.sqlite');
    TFile.Copy(Res.Proj, Clr);
    TT3.Go(Fx, ['index', Code, '--db', Clr, '--resolve-only', '--library-db', Lib2]);
    var Cl: TTwinRows:= TT46.ResRefs(Fx, Clr);
    var CRead: TArray<string>:= Snap(Cl, ksRead);
    var CType: TArray<string>:= Snap(Cl, ksType);
    var NR: Integer:= Lost(LibRead, CRead);
    var NT: Integer:= Lost(LibType, CType);
    FRec.Add(IdP2, (Length(CRead) = 0) and (Length(CType) = 0) and (NR = Length(LibRead)) and (NT = Length(LibType)),
      Format('reads left=%d types left=%d lost=%d/%d %d/%d', [Length(CRead), Length(CType), NR, Length(LibRead), NT, Length(LibType)]));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs19V167DoclfrTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19V167DoclfrTest.T1S19V167DoclfrCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S19V167DoclfrCheck', [IdS1, IdC1, IdC2, IdC3, IdC4, IdP1, IdP2]);
  TDUnitX.RegisterTestFixture(TDLT4fs19V167DoclfrTest);

end.
