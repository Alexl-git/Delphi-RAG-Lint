unit DLT.T4ds6.V1511ResParenlessLibraryCall;

/// <summary>Twin of run_v1511_RES_parenless_library_call.ps1: a bare read naming a LIBRARY function callable without arguments is a call (external_kind parenless-call) and its enclosing routine takes the library routine's effect flag g; @F is a proc-value and takes no g; a project routine of the same name wins; with no library store nothing binds.</summary>
/// <remarks>All 8 checks (1:1). Fixture tests\autotest\fixtures\v1511-RES built in a scratch folder. DRAGLINT_LIBRARY_EFFECTS is cleared for the whole fixture build, as the runner does, and restored. Spawned engine. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_RES_parenless_library_call.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6V1511ResParenlessLibraryCallTest = class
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
    procedure T1V1511ResParenlessLibraryCallCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

/// <summary>Whether the effect summary of one routine lists a flag (the runners' Test-ResFlag over Get-ResSummaries).</summary>
function SummaryHas(const pRows: TTwinRows; const pQn, pFlag: string): Boolean;
begin
  Result:= False;
  for var R: Integer in pRows.Idx(['qualified_name', pQn]) do
    for var F: string in pRows.Cell(R, 'effect_summary').Split([',']) do
      if SameText(F, pFlag) then
        Exit(True);
end;

procedure TDLT4ds6V1511ResParenlessLibraryCallTest.SetupFixture;
const
  CWant = 'ResLib.ResBump';
  CUnit = 'uResUse.pas';
  CParenless = 'parenless-call';
  CProcValue = 'proc-value';
  CSummary = 'select s.qualified_name, f.effect_summary from symbols s join symbol_facts f on f.symbol_id = s.id';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6resparenless');
  var Saved: string:= GetEnvironmentVariable('DRAGLINT_LIBRARY_EFFECTS');
  SetEnvironmentVariable('DRAGLINT_LIBRARY_EFFECTS', nil);
  try
    var Db: TT46Res:= TT46.BuildRes(Fx);
    var Refs: TTwinRows:= TT46.ResRefs(Fx, Db.Proj);
    var Bare: TTwinRows:= TT46.ResRefs(Fx, Db.NoLib);
    var Sum: TTwinRows:= TT3.Sql(Fx, Db.Proj, CSummary);
    var Sum0: TTwinRows:= TT3.Sql(Fx, Db.NoLib, CSummary);
    var A: Integer:= TT46.ResOne(Refs, CUnit, 'CheckBump', 'read', 'ResBump');
    FRec.Add('c1 AFlag and ResBump -> ResLib.ResBump [parenless-call]', TT46.Tgt(Refs, A, CWant) and SameText(Refs.Cell(A, 'xkind'), CParenless), Format('row %d target ''%s'' [%s]', [A, Refs.Cell(A, 'target'), Refs.Cell(A, 'xkind')]));
    var B: Integer:= TT46.ResOne(Refs, CUnit, 'WrapBare', 'read', 'ResBump');
    FRec.Add('c2 Result := ResBump -> ResLib.ResBump [parenless-call]', TT46.Tgt(Refs, B, CWant) and SameText(Refs.Cell(B, 'xkind'), CParenless), Format('row %d target ''%s'' [%s]', [B, Refs.Cell(B, 'target'), Refs.Cell(B, 'xkind')]));
    var C: Integer:= TT46.ResOne(Refs, 'ResProg.dpr', '', 'read', 'ResBump');
    FRec.Add('c3 .dpr main block: ResBump -> ResLib.ResBump [parenless-call]', TT46.Tgt(Refs, C, CWant) and SameText(Refs.Cell(C, 'xkind'), CParenless), Format('row %d target ''%s'' [%s]', [C, Refs.Cell(C, 'target'), Refs.Cell(C, 'xkind')]));
    FRec.Add('c4 purity: WrapBare carries g from the library ResBump', SummaryHas(Sum, 'uResUse.WrapBare', 'g'), 'summary');
    var D: Integer:= TT46.ResOne(Refs, CUnit, 'AddrOnly', 'read', 'ResBump');
    FRec.Add('c5 @ResBump -> ResLib.ResBump [proc-value], AddrOnly takes no g', TT46.Tgt(Refs, D, CWant) and SameText(Refs.Cell(D, 'xkind'), CProcValue) and not SummaryHas(Sum, 'uResUse.AddrOnly', 'g'), Format('row %d target ''%s'' [%s]', [D, Refs.Cell(D, 'target'), Refs.Cell(D, 'xkind')]));
    var E: Integer:= TT46.ResOne(Refs, CUnit, 'ArgOnly', 'read', 'ResNeedsArg');
    FRec.Add('c6 @ResNeedsArg -> ResLib.ResNeedsArg [proc-value]', TT46.Tgt(Refs, E, 'ResLib.ResNeedsArg') and SameText(Refs.Cell(E, 'xkind'), CProcValue), Format('row %d target ''%s'' [%s]', [E, Refs.Cell(E, 'target'), Refs.Cell(E, 'xkind')]));
    var Own: Integer:= TT46.ResOne(Refs, 'uResShadow.pas', 'CallOwn', 'read', 'ResOwn');
    FRec.Add('c7 a project ResOwn wins: no external_target', (Own >= 0) and (Refs.Cell(Own, 'target') = ''), 'row ' + IntToStr(Own));
    var Leak: Integer:= 0;
    for var R: Integer in TT46.ResSel(Bare, '*', '*', 'read', '*') do
      if Bare.Cell(R, 'target') <> '' then
        Inc(Leak);
    FRec.Add('c8 no library store: no read target, WrapBare without g', (Leak = 0) and not SummaryHas(Sum0, 'uResUse.WrapBare', 'g'), 'leak ' + IntToStr(Leak));
  finally
    SetEnvironmentVariable('DRAGLINT_LIBRARY_EFFECTS', (if Saved = '' then nil else PChar(Saved)));
    Fx.Free;
  end;
end;

procedure TDLT4ds6V1511ResParenlessLibraryCallTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6V1511ResParenlessLibraryCallTest.T1V1511ResParenlessLibraryCallCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V1511ResParenlessLibraryCallCheck', ['c1 AFlag and ResBump -> ResLib.ResBump [parenless-call]',
    'c2 Result := ResBump -> ResLib.ResBump [parenless-call]',
    'c3 .dpr main block: ResBump -> ResLib.ResBump [parenless-call]',
    'c4 purity: WrapBare carries g from the library ResBump',
    'c5 @ResBump -> ResLib.ResBump [proc-value], AddrOnly takes no g',
    'c6 @ResNeedsArg -> ResLib.ResNeedsArg [proc-value]',
    'c7 a project ResOwn wins: no external_target',
    'c8 no library store: no read target, WrapBare without g']);
  TDUnitX.RegisterTestFixture(TDLT4ds6V1511ResParenlessLibraryCallTest);

end.
