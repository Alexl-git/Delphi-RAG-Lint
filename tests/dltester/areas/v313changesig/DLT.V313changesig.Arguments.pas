unit DLT.V313changesig.Arguments;

/// <summary>2.13 CHANGESIG313. change-signature drops or moves an argument only when each name in it is a constant, a local
/// variable, a parameter or a field; otherwise it refuses with the file and the line.</summary>
/// <remarks>RED on the engine before: DropGetter, DropBare, DropUnknown, DropIndex, SwapGetter, SwapBare. It looked for calls with
/// brackets only, so a property with a getter and a call without brackets were dropped or moved without a word. The other checks are
/// the positive controls: planned on both engines. Category v313changesig.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One fixture unit, indexed once; one plan for each routine in it.</summary>
  [TestFixture]
  [Category('v313changesig')]
  TDLTV313changesigArgumentsTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    procedure CheckPlan(const pRoutine: string; const pChange: array of string; pRefused: Boolean);
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id: the routine of the fixture.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V313changesigArgumentsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.T4cs5.Common;

const
  AREA = 'v313changesig';
  FIXTURE = 'tests\dltester\areas\v313changesig\fixture\app';
  APP = 'app';
  USE_UNIT = 'CsArgs.pas';
  NONE = 'none';
  DROP_B: array[0..1] of string = ('--remove', 'B');
  SWAP: array[0..1] of string = ('--order', 'B,A');

{ pRefused: exit 2, and the message names the file and the line of the call; else the change is planned. }
procedure TDLTV313changesigArgumentsTest.CheckPlan(const pRoutine: string; const pChange: array of string; pRefused: Boolean);
begin
  var Lines: TArray<string>:= FFx.Text(APP + '\' + USE_UNIT).Replace(#13, '').Split([#10]);
  var Line: Integer:= 0;
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].EndsWith('// ' + pRoutine) then Line:= I + 1;
  var Res: TC4Res:= FFx.Run(['change-signature', '--name', 'CsArgs.' + pRoutine, pChange[0], pChange[1], '--db', FFx.Db, '--library-db', NONE, '--plan']);
  var IsRefused: Boolean:= ContainsText(Res.Out, 'REFUSED (argument-has-call)') and ContainsText(Res.Out, Format('%s:%d', [USE_UNIT, Line]));
  FRec.Add(pRoutine, (Line > 0) and (if pRefused then IsRefused and (Res.Code <> 0) else (Res.Code = 0) and not ContainsText(Res.Out, 'REFUSED')), Res.Out);
end;

procedure TDLTV313changesigArgumentsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create(AREA);
  try
    FFx.CopyFixture(FIXTURE, APP);
    S5Go(FFx, FFx.Work, ['index', FFx.P(APP), '--deep', '--db', FFx.Db, '--library-db', NONE]);
    for var Refused: string in ['DropGetter', 'DropBare', 'DropUnknown', 'DropIndex'] do CheckPlan(Refused, DROP_B, True);
    for var Planned: string in ['DropField', 'DropLocal', 'DropConst', 'DropSet', 'DropText'] do CheckPlan(Planned, DROP_B, False);
    CheckPlan('SwapGetter', SWAP, True);
    CheckPlan('SwapBare', SWAP, True);
    CheckPlan('SwapPlain', SWAP, False);
    { the getter stays where it is }
    CheckPlan('KeepGetter', DROP_B, False);
  finally
    FreeAndNil(FFx);
  end;
end;

procedure TDLTV313changesigArgumentsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV313changesigArgumentsTest.V313changesigArgumentsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V313changesigArgumentsCheck', ['DropGetter', 'DropBare', 'DropUnknown', 'DropIndex', 'DropField', 'DropLocal', 'DropConst',
    'DropSet', 'DropText', 'SwapGetter', 'SwapBare', 'SwapPlain', 'KeepGetter']);
  TDUnitX.RegisterTestFixture(TDLTV313changesigArgumentsTest);

end.
