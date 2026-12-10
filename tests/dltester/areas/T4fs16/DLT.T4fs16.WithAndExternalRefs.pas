unit DLT.T4fs16.WithAndExternalRefs;

/// <summary>Twin of run_with_and_external_refs.ps1 (member A of the extractor batch of 2026-08-30): A1 -- `with A, B do` is ONE with node with repeated entity fields, a bare identifier in entity slot 2..n must be recorded (and slot 1 not double-emitted); A2 -- the `external` directive's library and name const expressions are value reads; the call universe is not widened (no `call` refs, T3i); the dead-IFDEF branch yields no ref while the taken branch does.</summary>
/// <remarks>Twin of run_with_and_external_refs.ps1. Same 15 checks as the runner (1:1; the labels are the runner's Check names). Spawned CLI calls (index --quiet, sql --json) on a scratch fixture DB; the runner's DlSqlite counts become COUNT(*) selects over `sql --json`. Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_with_and_external_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16WithExtRefsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S16WithExtCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  Fixture: array[0..59] of string = (
    'unit withext;',
    '',
    'interface',
    '',
    'const',
    '  ExtLibName  = ''user32.dll'';',
    '  ExtProcName = ''MessageBoxA'';',
    '',
    'type',
    '  TBoxA = class',
    '    AlphaA: Integer;',
    '  end;',
    '',
    '  TBoxB = class',
    '    BetaB: Integer;',
    '  end;',
    '',
    'function ExternallyBound(H: Integer): Integer; stdcall; external ExtLibName name ExtProcName;',
    '',
    'procedure Drive;',
    '',
    'implementation',
    '',
    'var',
    '  EntityOne       : TBoxA;',
    '  EntityTwo       : TBoxB;',
    '  SlotTwoOnly     : TBoxB;',
    '  HolderArr       : array [0..3] of Integer;',
    '  PlainGlobal     : Integer;',
    '  DeadBranchGlobal: Integer;',
    '  LiveBranchGlobal: Integer;',
    '',
    'function MakeBox: TBoxB;',
    'begin',
    '  result:= EntityTwo;',
    'end;',
    '',
    'procedure Drive;',
    'var',
    '  L: Integer;',
    'begin',
    '  with EntityOne, SlotTwoOnly do',
    '    L:= AlphaA + BetaB;',
    '  with EntityOne do',
    '    L:= AlphaA;',
    '  with EntityOne, TBoxB(HolderArr[0]) do',
    '    L:= BetaB;',
    '  with MakeBox do',
    '    L:= BetaB;',
    '  L:= PlainGlobal;',
    '  L:= Length(ExtLibName);',
    '{$IFDEF NEVER_DEFINED_IN_THIS_FIXTURE}',
    '  L:= DeadBranchGlobal;',
    '{$ELSE}',
    '  L:= LiveBranchGlobal;',
    '{$ENDIF}',
    '  Writeln(L);',
    'end;',
    '',
    'end.');

function CountRefs(pFx: TC4Fx; const pName: string; const pKind: string = ''): Integer;
begin
  var Q: string:= 'SELECT COUNT(*) FROM refs WHERE name_text LIKE ''' + pName + ''' COLLATE NOCASE';  // dl:ok sql-injection-concat@8c62 -- REVIEWED 2026-12-09 DTEST4F: the concatenated parts are literals of this twin and the DB is a scratch fixture
  if pKind <> '' then
    Q:= Q + ' AND kind = ''' + pKind + '''';
  var R: TTwinRows:= TT3.Sql(pFx, TT4fDb.Guard(pFx.Db), Q);
  Result:= (if (Length(R.Rows) > 0) and (Length(R.Rows[0]) > 0) then StrToIntDef(R.Rows[0][0], -1) else -1);
end;

procedure TDLT4fs16WithExtRefsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs16-withext');
  try
    var SB: TStringBuilder:= TStringBuilder.Create;
    try
      for var Ln: string in Fixture do
        SB.Append(Ln).Append(#10);
      Fx.Put('withext.pas', SB.ToString);
    finally
      SB.Free;
    end;
    TT3.Go(Fx, ['index', Fx.Work, '--db', TT4fDb.Guard(Fx.Db), '--quiet']);
    var SlotTwoOnly: Integer:= CountRefs(Fx, 'SlotTwoOnly');
    var EntityTwo: Integer:= CountRefs(Fx, 'EntityTwo');
    var EntityOne: Integer:= CountRefs(Fx, 'EntityOne');
    var HolderArr: Integer:= CountRefs(Fx, 'HolderArr');
    var MakeBox: Integer:= CountRefs(Fx, 'MakeBox');
    var PlainGlobal: Integer:= CountRefs(Fx, 'PlainGlobal');
    var ExtLibName: Integer:= CountRefs(Fx, 'ExtLibName');
    var ExtProcName: Integer:= CountRefs(Fx, 'ExtProcName');
    var DeadBranch: Integer:= CountRefs(Fx, 'DeadBranchGlobal');
    var LiveBranch: Integer:= CountRefs(Fx, 'LiveBranchGlobal');
    var LibCall: Integer:= CountRefs(Fx, 'ExtLibName', 'call');
    var ProcCall: Integer:= CountRefs(Fx, 'ExtProcName', 'call');
    var SlotCall: Integer:= CountRefs(Fx, 'SlotTwoOnly', 'call');
    FRec.Add('HAZARD: bare identifier in entity slot 2 is recorded', SlotTwoOnly >= 1, 'refs=' + IntToStr(SlotTwoOnly));
    FRec.Add('CONTROL: that name IS otherwise reachable (EntityTwo, read in MakeBox)', EntityTwo >= 1, 'refs=' + IntToStr(EntityTwo));
    FRec.Add('CONTROL: entity slot 1 is recorded', EntityOne >= 1, 'refs=' + IntToStr(EntityOne));
    FRec.Add('CONTROL: entity slot 1 is not DOUBLE-emitted', EntityOne = 3, 'refs=' + IntToStr(EntityOne) + ', expected exactly 3');  // dl:ok magic-literal@07e6 -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
    FRec.Add('CONTROL: subscript entity in slot 2 already recurses', HolderArr >= 1, 'refs=' + IntToStr(HolderArr));
    FRec.Add('CONTROL: call entity in slot 1 already recurses', MakeBox >= 1, 'refs=' + IntToStr(MakeBox));
    FRec.Add('CONTROL: a global read outside any with is recorded', PlainGlobal >= 1, 'refs=' + IntToStr(PlainGlobal));
    FRec.Add('HAZARD: the name-expression const is recorded', ExtProcName >= 1, 'refs=' + IntToStr(ExtProcName));
    FRec.Add('HAZARD: the library-expression const is recorded', ExtLibName >= 2, 'refs=' + IntToStr(ExtLibName));
    FRec.Add('CONTROL: the same const read normally IS recorded', ExtLibName >= 1, 'refs=' + IntToStr(ExtLibName));
    FRec.Add('external libexpr const is not a call site', LibCall = 0, 'call refs=' + IntToStr(LibCall));
    FRec.Add('external name const is not a call site', ProcCall = 0, 'call refs=' + IntToStr(ProcCall));
    FRec.Add('a with-entity is not a call site', SlotCall = 0, 'call refs=' + IntToStr(SlotCall));
    FRec.Add('an identifier in a never-taken branch yields NO ref', DeadBranch = 0, 'refs=' + IntToStr(DeadBranch));
    FRec.Add('CONTROL: the same shape in the TAKEN branch fires', LiveBranch >= 1, 'refs=' + IntToStr(LiveBranch));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs16WithExtRefsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16WithExtRefsTest.T1S16WithExtCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S16WithExtCheck', ['HAZARD: bare identifier in entity slot 2 is recorded', 'CONTROL: that name IS otherwise reachable (EntityTwo, read in MakeBox)',
    'CONTROL: entity slot 1 is recorded', 'CONTROL: entity slot 1 is not DOUBLE-emitted', 'CONTROL: subscript entity in slot 2 already recurses',
    'CONTROL: call entity in slot 1 already recurses', 'CONTROL: a global read outside any with is recorded', 'HAZARD: the name-expression const is recorded',
    'HAZARD: the library-expression const is recorded', 'CONTROL: the same const read normally IS recorded', 'external libexpr const is not a call site',
    'external name const is not a call site', 'a with-entity is not a call site', 'an identifier in a never-taken branch yields NO ref',
    'CONTROL: the same shape in the TAKEN branch fires']);
  TDUnitX.RegisterTestFixture(TDLT4fs16WithExtRefsTest);

end.
