unit DLT.T4fs16.UnitQualifiedRoutineRefs;

/// <summary>Twin of run_unit_qualified_routine_refs.ps1 (ref-gap G2): a UNIT-QUALIFIED reference to a routine (Alpha.Beta.Tools.Proc, a dotted unit name) must be recorded in `refs` in three expression positions (assignment rhs, call argument, operand), as kind member-access and never as a call, a routine nobody references stays at zero refs (negative control), and find-callers sees all three call sites.</summary>
/// <remarks>Twin of run_unit_qualified_routine_refs.ps1. Same 7 checks as the runner (1:1): fixture indexed, cases 1-6. Spawned CLI calls (index --rebuild, sql --json, query find-callers) on a scratch fixture DB. Category T4fs16.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unit_qualified_routine_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs16')]
  TDLT4fs16UqRefsTest = class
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
    procedure T1S16UqRefsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  SrcTools = 'unit Alpha.Beta.Tools;'#10#10'interface'#10#10'type'#10'  TIntFunc = function: Integer;'#10#10'function Hooked: Integer;'#10'function Passed: Integer;'#10 +
    'function Valued: Integer;'#10'function NeverUsed: Integer;'#10#10'implementation'#10#10'function Hooked: Integer;'#10'begin'#10'  Result:= 1;'#10'end;'#10#10 +
    'function Passed: Integer;'#10'begin'#10'  Result:= 2;'#10'end;'#10#10'function Valued: Integer;'#10'begin'#10'  Result:= 3;'#10'end;'#10#10 +
    'function NeverUsed: Integer;'#10'begin'#10'  Result:= 4;'#10'end;'#10#10'end.'#10;
  SrcConsumer = 'unit uConsumer;'#10#10'interface'#10#10'uses'#10'  Alpha.Beta.Tools;'#10#10'procedure Drive;'#10#10'implementation'#10#10'var'#10'  GHook: TIntFunc;'#10#10 +
    'procedure Register(AFn: TIntFunc);'#10'begin'#10'end;'#10#10'procedure Drive;'#10'var'#10'  N: Integer;'#10'begin'#10'  GHook:= Alpha.Beta.Tools.Hooked;'#10 +
    '  Register(Alpha.Beta.Tools.Passed);'#10'  N:= Alpha.Beta.Tools.Valued * 2;'#10'  if N > 0 then Exit;'#10'end;'#10#10'end.'#10;

function RefCount(pFx: TC4Fx; const pName: string; pCallOnly: Boolean): Integer;
begin
  var Q: string:= 'SELECT COUNT(*) FROM refs WHERE name_text LIKE ''' + pName + ''' COLLATE NOCASE' + (if pCallOnly then ' AND kind = ''call''' else '');  // dl:ok sql-injection-concat@fb08 -- REVIEWED 2026-12-09 DTEST4F: the concatenated parts are literals of this twin and the DB is a scratch fixture
  var R: TTwinRows:= TT3.Sql(pFx, TT4fDb.Guard(pFx.Db), Q);
  Result:= (if (Length(R.Rows) > 0) and (Length(R.Rows[0]) > 0) then StrToIntDef(R.Rows[0][0], -1) else -1);
end;

procedure TDLT4fs16UqRefsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs16-uqref');
  try
    Fx.Put('Alpha.Beta.Tools.pas', SrcTools);
    Fx.Put('uConsumer.pas', SrcConsumer);
    TT3.Go(Fx, ['index', Fx.Work, '--db', TT4fDb.Guard(Fx.Db), '--rebuild']);
    FRec.Add('fixture indexed', TFile.Exists(Fx.Db), Fx.Db);
    var Hooked: Integer:= RefCount(Fx, 'Hooked', False);
    var Passed: Integer:= RefCount(Fx, 'Passed', False);
    var Valued: Integer:= RefCount(Fx, 'Valued', False);
    var Never: Integer:= RefCount(Fx, 'NeverUsed', False);
    var HookedC: Integer:= RefCount(Fx, 'Hooked', True);
    var PassedC: Integer:= RefCount(Fx, 'Passed', True);
    var ValuedC: Integer:= RefCount(Fx, 'Valued', True);
    FRec.Add('1 an assignment rhs records a ref (GHook := Alpha.Beta.Tools.Hooked)', Hooked >= 1, 'refs=' + IntToStr(Hooked));
    FRec.Add('2 a call ARGUMENT records a ref (Register(Alpha.Beta.Tools.Passed))', Passed >= 1, 'refs=' + IntToStr(Passed));
    FRec.Add('3 an OPERAND records a ref (N := Alpha.Beta.Tools.Valued * 2)', Valued >= 1, 'refs=' + IntToStr(Valued));
    FRec.Add('4 and the ref is NOT recorded as a call', (HookedC = 0) and (PassedC = 0) and (ValuedC = 0),
      'call-kind refs: ' + IntToStr(HookedC) + '/' + IntToStr(PassedC) + '/' + IntToStr(ValuedC));
    FRec.Add('5 NEGATIVE CONTROL: a routine nobody references stays at zero refs', Never = 0, 'NeverUsed has ' + IntToStr(Never) + ' ref(s)');
    var Seen: Integer:= 0;
    for var Nm: string in ['Hooked', 'Passed', 'Valued'] do
      if TT3.Go(Fx, ['query', 'find-callers', '--name', Nm, '--db', TT4fDb.Guard(Fx.Db)]).StdOut.ToLower.Contains('uconsumer.pas') then
        Inc(Seen);
    FRec.Add('6 find-callers resolves all three qualified call sites', Seen = 3, IntToStr(Seen) + ' of 3');  // dl:ok magic-literal@700d -- REVIEWED 2026-12-09 DTEST4F: twin mirrors the PowerShell runner literal for literal, check for check; a named constant would not change what is accepted
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs16UqRefsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs16UqRefsTest.T1S16UqRefsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S16UqRefsCheck', ['fixture indexed', '1 an assignment rhs records a ref (GHook := Alpha.Beta.Tools.Hooked)',
    '2 a call ARGUMENT records a ref (Register(Alpha.Beta.Tools.Passed))', '3 an OPERAND records a ref (N := Alpha.Beta.Tools.Valued * 2)',
    '4 and the ref is NOT recorded as a call', '5 NEGATIVE CONTROL: a routine nobody references stays at zero refs',
    '6 find-callers resolves all three qualified call sites']);
  TDUnitX.RegisterTestFixture(TDLT4fs16UqRefsTest);

end.
